"""Checks a mod's Lua against the PZwiki pages "Lua (language)" and "Typing": modules instead of globals, and type annotations that
fit the code. It needs nothing but Python, and it doesn't run any Lua.

It also asks EmmyLua, the type checker that the PZwiki recommends, if that is there: the program emmylua_check on the PATH, the library
folder of Umbrella in the environment variable PZ_UMBRELLA, and the settings in .emmyrc.json, in the folder with the mod's sources.

usage: check_lua.py LUA_FOLDER [--game GAME_FOLDER] [--uses LUA_FOLDER]... [--any-loop]

LUA_FOLDER   the mod's media/lua folder, with shared, client and server in it. If media/registries.lua is there, it is checked, too
--game       the game's folder. With it, the names and the types of the game's Lua and Java are checked too
--uses       the media/lua folder of another mod whose modules this one requires (for addons)
--any-loop   allow ipairs and table.insert

What it reports:
- globals that the mod defines, except a class or a function that is stored under a name for the game to find: _G[Class.Type] = Class or
  _G[FUNCTION_NAME] = aFunction
- modules: a required file that is missing or returns nothing, files that require each other, and shared or server files that
  require client files (a dedicated server has none of those)
- annotations: a named function without @param for each parameter or without @return, types and fields that are not declared, and
  arguments, results and assignments that don't fit the declared types
- unused locals, names of one or two letters (other than i, j, x, y, z, dx, dy, dz, id and ok), and code in comments
- ipairs and table.insert, because the wiki prefers numbered loops
"""
import json
import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

# ---- Lua ----------------------------------------------------------------------------------------------------------------------

TOKENS = re.compile(r"""(?P<space>\s+) | (?P<comment>--(?!\[=*\[)[^\n]*) | (?P<long>(?:--)?\[(?P<eq>=*)\[.*?\](?P=eq)\])
    | (?P<string>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*') | (?P<number>0[xX][0-9a-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)
    | (?P<name>[A-Za-z_]\w*) | (?P<sign>\.\.\.|\.\.|==|~=|<=|>=|[-+*/%^\#<>=(){}\[\];:,.])""", re.X | re.S)
KEYWORDS = set("and break do else elseif end false for function if in local nil not or repeat return then true until while".split())
PRIORITY = {"or": (1, 1), "and": (2, 2), "<": (3, 3), ">": (3, 3), "<=": (3, 3), ">=": (3, 3), "~=": (3, 3), "==": (3, 3),
            "..": (5, 4), "+": (6, 6), "-": (6, 6), "*": (7, 7), "/": (7, 7), "%": (7, 7), "^": (10, 9)}


class Node:
    def __init__(self, kind, line, **parts):
        self.__dict__.update(parts, kind=kind, line=line)


class Variable:
    def __init__(self, name, line, kind):
        self.name, self.line, self.kind, self.type, self.declared, self.reads = name, line, kind, None, False, 0
        self.changes = False                                    # whether something is assigned to it after its declaration


class Lua:
    """One file: its syntax tree, and its comments by line. Every name knows its local variable, or None for a global."""

    def __init__(self, text, name):
        self.name, self.comments, self.tokens, self.at = name, {}, [], 0
        line, position = 1, 0
        while position < len(text):
            match = TOKENS.match(text, position)
            if not match:
                raise SyntaxError(f"{name}:{line}: can't read {text[position:position + 20]!r}")
            kind, word = match.lastgroup if match.lastgroup != "eq" else "long", match[0]
            if kind == "comment" or kind == "long" and word.startswith("--"):
                self.comments[line] = (word, not text[text.rfind("\n", 0, position) + 1:position].strip())
            elif kind != "space":
                self.tokens.append(("keyword" if word in KEYWORDS else "string" if kind == "long" else kind, word, line))
            line += word.count("\n")
            position = match.end()
        self.tokens.append(("end of file", "", line))
        self.scopes, self.inside, self.variables, self.functions = [{}], [], [], []
        self.main = Node("function", 1, params=[], vararg=True, returns=[], method=False, name="the file")
        self.inside.append(self.main)
        self.main.body = self.block()
        if self.kind != "end of file":
            self.fail()

    kind = property(lambda self: self.tokens[self.at][0])
    word = property(lambda self: self.tokens[self.at][1] if self.tokens[self.at][0] != "string" else "")
    line = property(lambda self: self.tokens[self.at][2])

    def fail(self):
        raise SyntaxError(f"{self.name}:{self.line}: unexpected {self.tokens[self.at][1]!r}")

    def next(self):
        self.at += 1
        return self.tokens[self.at - 1][1]

    def take(self, word):
        found = self.word == word
        self.at += found
        return found

    def expect(self, word):
        if not self.take(word):
            self.fail()

    def take_name(self):
        if self.kind != "name":
            self.fail()
        return self.next()

    def declare(self, name, line, kind="local"):
        variable = Variable(name, line, kind)
        self.scopes[-1][name] = variable
        self.variables.append(variable)
        return variable

    def block(self):
        self.scopes.append({})
        body = []
        while self.word not in ("end", "else", "elseif", "until") and self.kind != "end of file":
            statement = self.statement()
            if statement:
                body.append(statement)
        self.scopes.pop()
        return body

    def statement(self):
        line, word = self.line, self.word
        if self.take(";"):
            return None
        if self.take("if"):
            tests = [(self.expression(), self.expect("then"), self.block())]
            other = None
            while self.word == "elseif":
                self.next()
                tests.append((self.expression(), self.expect("then"), self.block()))
            if self.take("else"):
                other = self.block()
            self.expect("end")
            return Node("if", line, tests=[(test, body) for test, _, body in tests], other=other)
        if self.take("while"):
            test = self.expression()
            self.expect("do")
            body = self.block()
            self.expect("end")
            return Node("while", line, test=test, body=body)
        if self.take("do"):
            body = self.block()
            self.expect("end")
            return Node("do", line, body=body)
        if self.take("repeat"):
            self.scopes.append({})                      # the condition can see the locals of the body
            body = []
            while self.word != "until":
                statement = self.statement()
                if statement:
                    body.append(statement)
            self.next()
            test = self.expression()
            self.scopes.pop()
            return Node("repeat", line, body=body, test=test)
        if self.take("for"):
            names = [self.take_name()]
            if self.take("="):
                limits = [self.expression()]
                while self.take(","):
                    limits.append(self.expression())
                kind = "count"
            else:
                while self.take(","):
                    names.append(self.take_name())
                self.expect("in")
                limits, kind = self.expressions(), "each"
            self.expect("do")
            self.scopes.append({})
            variables = [self.declare(name, line, "loop") for name in names]
            body = self.block()
            self.scopes.pop()
            self.expect("end")
            return Node(kind, line, variables=variables, values=limits, body=body)
        if self.take("function"):
            target = self.name_of(self.take_name(), line)
            method = False
            while self.word in (".", ":"):
                method = self.next() == ":"
                target = Node("member", line, object=target, name=self.take_name())
            return Node("assign", line, targets=[target], values=[self.function(line, method)], named=True)
        if self.take("local"):
            if self.take("function"):
                variable = self.declare(self.take_name(), line)
                return Node("local", line, variables=[variable], values=[self.function(line)], named=True)
            names = [self.take_name()]
            while self.take(","):
                names.append(self.take_name())
            values = self.expressions() if self.take("=") else []
            return Node("local", line, variables=[self.declare(name, line) for name in names], values=values, named=False)
        if self.take("return"):
            ends = self.word in ("end", "else", "elseif", "until", ";") or self.kind == "end of file"
            result = Node("return", line, values=[] if ends else self.expressions())
            self.take(";")
            self.inside[-1].returns.append(result)
            return result
        if self.take("break"):
            return Node("break", line)
        first = self.primary()
        if self.word in ("=", ","):
            targets = [first]
            while self.take(","):
                targets.append(self.primary())
            self.expect("=")
            for target in targets:
                if target.kind == "name" and target.variable:
                    target.variable.changes = True
            return Node("assign", line, targets=targets, values=self.expressions(), named=False)
        if first.kind != "call":
            self.fail()
        return Node("do call", line, call=first)

    def name_of(self, name, line):
        for scope in reversed(self.scopes):
            if name in scope:
                return Node("name", line, name=name, variable=scope[name])
        return Node("name", line, name=name, variable=None)

    def function(self, line, method=False):
        node = Node("function", line, params=[], vararg=False, returns=[], method=method, name="a function")
        self.functions.append(node)
        self.scopes.append({})
        if method:
            node.me = self.declare("self", line, "self")
        self.expect("(")
        while not self.take(")"):
            if self.take("..."):
                node.vararg = True
            else:
                node.params.append(self.declare(self.take_name(), line, "parameter"))
            self.take(",")
        self.inside.append(node)
        node.body = self.block()
        node.last = self.line
        self.expect("end")
        self.inside.pop()
        self.scopes.pop()
        return node

    def expressions(self):
        found = [self.expression()]
        while self.take(","):
            found.append(self.expression())
        return found

    def expression(self, limit=0):
        line = self.line
        if self.word in ("not", "-", "#"):
            left = Node("unary", line, sign=self.next(), value=self.expression(8))
        else:
            left = self.simple()
        while self.word in PRIORITY and PRIORITY[self.word][0] > limit:
            line, sign = self.line, self.next()
            left = Node("binary", line, sign=sign, left=left, right=self.expression(PRIORITY[sign][1]))
        return left

    def simple(self):
        line = self.line
        if self.kind in ("number", "string"):
            kind = self.kind
            return Node(kind, line, text=self.next())
        if self.word in ("nil", "true", "false", "..."):
            return Node(self.next(), line)
        if self.take("function"):
            return self.function(line)
        return self.table() if self.word == "{" else self.primary()

    def primary(self):
        line = self.line
        if self.take("("):
            node = Node("brackets", line, value=self.expression())
            self.expect(")")
        else:
            node = self.name_of(self.take_name(), line)
        while True:
            line = self.line
            if self.take("."):
                node = Node("member", line, object=node, name=self.take_name())
            elif self.take("["):
                node = Node("index", line, object=node, key=self.expression())
                self.expect("]")
            elif self.take(":"):
                name = self.take_name()
                node = Node("call", line, object=node, method=name, args=self.arguments(), brackets=True)
            elif self.word in ("(", "{") or self.kind == "string":
                brackets = self.word == "("
                node = Node("call", line, function=node, method=None, args=self.arguments(), brackets=brackets)
            else:
                return node

    def arguments(self):
        if self.kind == "string":
            return [Node("string", self.line, text=self.next())]
        if self.word == "{":
            return [self.table()]
        self.expect("(")
        if self.take(")"):
            return []
        found = self.expressions()
        self.expect(")")
        return found

    def table(self):
        node = Node("table", self.line, list=[], named=[], keyed=[])
        self.expect("{")
        while not self.take("}"):
            if self.take("["):
                key = self.expression()
                self.expect("]")
                self.expect("=")
                node.keyed.append((key, self.expression()))
            elif self.kind == "name" and self.tokens[self.at + 1][1] == "=" and self.tokens[self.at + 1][0] == "sign":
                name, line = self.next(), self.line
                self.next()
                node.named.append((name, self.expression(), line))
            else:
                node.list.append(self.expression())
            if not self.take(",") and not self.take(";") and self.word != "}":
                self.fail()
        return node


# ---- types --------------------------------------------------------------------------------------------------------------------
# A type is a set of possibilities: ("string",), ("text", "N"), ("list", type), ("map", key, value), ("class", name),
# ("java", path, arguments), ("shape", fields, items) for a table that was just written down, or a Signature for a function.

def one(*parts):
    return frozenset([parts])


ANY, NIL, TRUE, FALSE, INTEGER, NUMBER, STRING, TABLE, FUNCTION = map(one, ("any", "nil", "true", "false", "integer", "number", "string", "table", "function"))
BOOLEAN = TRUE | FALSE
BASIC = {"any": ANY, "nil": NIL, "boolean": BOOLEAN, "integer": INTEGER, "number": NUMBER, "string": STRING, "table": TABLE, "function": FUNCTION,
         "unknown": ANY, "userdata": ANY, "true": TRUE, "false": FALSE}


class Signature:
    def __init__(self, params=(), rest=None, returns=(), more=None, method=False):
        self.params, self.rest = list(params), rest             # params: (name, type). rest: the type of "...", or None without it
        self.returns, self.more, self.method = list(returns), more, method


def either(*types):
    found = frozenset().union(*types)
    if ("any",) in found:
        return ANY
    if ("number",) in found:
        found -= INTEGER
    if ("string",) in found:
        found = frozenset(each for each in found if each[0] != "text") if all(isinstance(each, tuple) for each in found) else found
    return found


def show(kind):
    words = ["boolean"] if BOOLEAN <= frozenset(kind) else []
    for each in frozenset(kind) - (BOOLEAN if words else frozenset()):
        if isinstance(each, Signature):
            words.append("fun(" + ", ".join(name for name, _ in each.params) + ")")
        elif each[0] == "text":
            words.append(f'"{each[1]}"')
        elif each[0] == "list":
            words.append(show(each[1]) + "[]")
        elif each[0] == "map":
            words.append(f"table<{show(each[1])}, {show(each[2])}>")
        elif each[0] == "class":
            words.append(each[1])
        elif each[0] == "java":
            words.append(re.split(r"[/$]", each[1])[-1])
        elif each[0] == "shape":
            words.append("{ " + ", ".join(name for name, _ in each[1]) + " }")
        else:
            words.append(each[0])
    return "|".join(sorted(words))


class TypeReader:
    WORDS = re.compile(r"\s*(\"[^\"]*\"|'[^']*'|\.\.\.|[A-Za-z_][\w.]*|[|?(){}<>,:\[\]])")

    def __init__(self, text, find):
        self.text, self.at, self.find = text, 0, find

    def peek(self):
        match = self.WORDS.match(self.text, self.at)
        return match[1] if match else ""

    def take(self, word=None):
        match = self.WORDS.match(self.text, self.at)
        if not match or word and match[1] != word:
            if word:
                return False
            raise ValueError(f"can't read the type in {self.text!r}")
        self.at = match.end()
        return match[1]

    def expect(self, word):
        if not self.take(word):
            raise ValueError(f"{word!r} is missing in {self.text!r}")

    def type(self):
        found = self.item()
        while self.take("|"):
            found = either(found, self.item())
        return found

    def item(self):
        word = self.take()
        if word[0] in "\"'":
            found = one("text", word[1:-1])
        elif word == "(":
            found = self.type()
            self.expect(")")
        elif word == "{":
            while not self.take("}"):
                self.take()
            found = TABLE
        elif word == "fun":
            found = frozenset([self.function()])
        elif word == "table" and self.take("<"):
            key = self.type()
            self.expect(",")
            found = one("map", key, self.type())
            self.expect(">")
        elif re.match(r"[A-Za-z_]", word):
            arguments = []
            if self.take("<"):
                arguments.append(self.type())
                while self.take(","):
                    arguments.append(self.type())
                self.expect(">")
            found = self.find(word, tuple(arguments))
        else:
            raise ValueError(f"can't read the type in {self.text!r}")
        while True:
            if self.text.startswith("[]", self.at):
                self.at += 2
                found = one("list", found)
            elif self.text.startswith("?", self.at):
                self.at += 1
                found = either(found, NIL)
            else:
                return found

    def function(self):
        made = Signature()
        self.expect("(")
        while not self.take(")"):
            name = self.take()
            missing = self.take("?")
            kind = self.type() if self.take(":") else ANY
            if name == "...":
                made.rest = kind
            else:
                made.params.append((name, either(kind, NIL) if missing else kind))
            self.take(",")
        if self.take(":"):
            made.returns.append(self.type())
            while self.take(","):
                made.returns.append(self.type())
        return made

    def rest(self):
        return self.text[self.at:].strip()


# ---- the game -----------------------------------------------------------------------------------------------------------------

JAVA_BASIC = {"java/lang/String": STRING, "java/lang/Object": ANY, "java/lang/Boolean": BOOLEAN, "java/lang/Integer": INTEGER, "java/lang/Long": INTEGER,
              "java/lang/Short": INTEGER, "java/lang/Byte": INTEGER, "java/lang/Double": NUMBER, "java/lang/Float": NUMBER, "java/lang/Number": NUMBER,
              "se/krka/kahlua/vm/KahluaTable": TABLE, "se/krka/kahlua/vm/LuaClosure": FUNCTION, "java/lang/CharSequence": STRING}
LETTERS = {"B": INTEGER, "S": INTEGER, "I": INTEGER, "J": INTEGER, "F": NUMBER, "D": NUMBER, "Z": BOOLEAN, "C": STRING, "V": NIL}


def java_type(text, at=0):
    """Reads one type of a descriptor or a generic signature. Returns it with the position after it."""
    letter = text[at]
    if letter in LETTERS:
        return LETTERS[letter], at + 1
    if letter == "[":
        return ANY, java_type(text, at + 1)[1]
    if letter == "T":
        return ANY, text.index(";", at) + 1
    end = re.compile(r"[<;]").search(text, at).start()
    name, arguments = text[at + 1:end], []
    while text[end] != ";":
        if text[end] == "<":
            end += 1
            while text[end] != ">":
                if text[end] == "*":
                    arguments.append(ANY)
                    end += 1
                    continue
                end += text[end] in "+-"
                kind, end = java_type(text, end)
                arguments.append(kind)
            end += 1
        else:                                           # an inner class of a generic one
            stop = re.compile(r"[<;]").search(text, end + 1).start()
            name, arguments, end = name + "$" + text[end + 1:stop], [], stop
    return JAVA_BASIC.get(name) or one("java", name, tuple(arguments)), end + 1


class JavaClass:
    """The public methods and constants of a class file."""

    def __init__(self, data):
        self.data, self.at, self.constants = data, 8, {}
        number, count = 1, self.read(2)
        while number < count:
            tag = self.read(1)
            if tag == 1:
                size = self.read(2)
                self.constants[number] = data[self.at:self.at + size].decode("utf-8", "replace")
                self.at += size
            elif tag in (7, 8, 16, 19, 20):
                self.constants[number] = (tag, self.read(2))
            else:
                self.at += {3: 4, 4: 4, 5: 8, 6: 8, 15: 3}.get(tag, 4)
            number += 2 if tag in (5, 6) else 1
        self.at += 2
        self.name = self.class_name(self.read(2))
        parents = [self.read(2)] + [self.read(2) for _ in range(self.read(2))]
        self.parents = [self.class_name(each) for each in parents if each]
        self.fields = {name: java_type(signature)[0] for name, signature, flags, _ in self.members() if flags & 9 == 9}
        self.methods, self.globals = {}, {}
        for name, signature, flags, lua_name in self.members():
            if flags & 1 and not flags & 0x1000:
                made = self.signature(signature)
                if flags & 0x80:                                # the last parameter takes any number of values
                    made.params.pop()
                    made.rest = ANY
                self.methods.setdefault(name, []).append(made)
                if lua_name:
                    self.globals.setdefault(lua_name, []).append(made)
        del self.data

    def read(self, size):
        self.at += size
        return int.from_bytes(self.data[self.at - size:self.at], "big")

    def class_name(self, number):
        return self.constants[self.constants[number][1]]

    def classes(self):
        return [self.constants[each[1]] for each in self.constants.values() if isinstance(each, tuple) and each[0] == 7]

    def members(self):
        for _ in range(self.read(2)):
            flags, name, signature, lua_name = self.read(2), self.constants[self.read(2)], self.constants[self.read(2)], None
            for _ in range(self.read(2)):
                kind, size = self.constants[self.read(2)], self.read(4)
                end = self.at + size
                if kind == "Signature":
                    signature = self.constants[self.read(2)]
                elif kind == "RuntimeVisibleAnnotations":
                    for _ in range(self.read(2)):
                        lua = self.constants[self.read(2)].endswith("/LuaMethod;")
                        for _ in range(self.read(2)):
                            key, tag = self.constants[self.read(2)], chr(self.read(1))
                            if tag not in "BCDFIJSZs":
                                break
                            value = self.constants.get(self.read(2))
                            if lua and key == "name":
                                lua_name = value
                        else:
                            continue
                        break
                self.at = end
            yield name, signature, flags, lua_name

    @staticmethod
    def signature(text):
        at, params = text.index("(") + 1, []
        while text[at] != ")":
            kind, at = java_type(text, at)
            params.append(("a value", either(kind, NIL) if any(each[0] == "java" for each in kind) else kind))
        result = java_type(text, at + 1)[0]
        return Signature(params, returns=[] if result == NIL else [result])


class Game:
    """The names that the game gives to Lua: the globals of its own Lua files, and its Java classes and functions."""

    def __init__(self, folder):
        self.known, self.loaded, self.names, self.lua, self.parents = folder is not None, {}, {}, set(), {}
        self.functions, self.others = {}, {}
        if not folder:
            return
        for path in Path(folder, "media/lua").rglob("*.lua"):
            text = path.read_text("utf-8", "replace")
            self.lua.update(re.findall(r"^[ \t]*(?:function[ \t]+)?(\w+)(?:[ \t]*,[ \t]*\w+)*[ \t]*(?:=(?!=)|[.:]\w+[ \t]*\(|\()", text, re.M))
            for name, parent in re.findall(r"^[ \t]*(\w+)[ \t]*=[ \t]*(\w+)[ \t]*:[ \t]*derive[ \t]*\(", text, re.M):
                self.parents[name] = parent
        jar = next(path for path in (Path(folder, "projectzomboid.jar"), Path(folder, "java/projectzomboid.jar")) if path.is_file())
        self.jar = zipfile.ZipFile(jar)
        self.files = set(self.jar.namelist())
        for name in self.java("zombie/Lua/LuaManager$Exposer").classes():
            self.names.setdefault(re.split(r"[/$]", name)[-1], name)
        self.functions = self.java("zombie/Lua/LuaManager$GlobalObject").globals
        # Lua can't use these by name, but a function of the game can return one of them. So annotations may name them.
        self.others = {re.split(r"[/$]", name[:-6])[-1]: name[:-6] for name in sorted(self.files, reverse=True)
                       if name.startswith(("zombie/", "fmod/")) and name.endswith(".class")}
        # Umbrella writes the class of a class with a dot, such as ClimateManager.ClimateFloat.
        self.others.update({name[:-6].rsplit("/", 1)[-1].replace("$", "."): name[:-6] for name in self.files
                            if name.startswith("zombie/") and "$" in name and name.endswith(".class")})

    def java(self, name):
        if name not in self.loaded:
            path = name + ".class"
            self.loaded[name] = JavaClass(self.jar.read(path)) if path in self.files else None
        return self.loaded[name]

    def family(self, name):
        """The class with all its superclasses and interfaces. None stands for one that is not in the game's jar."""
        seen, waiting = [], [name]
        while waiting:
            name = waiting.pop(0)
            if name in seen or name == "java/lang/Object":
                continue
            seen.append(name)
            found = self.java(name)
            waiting += found.parents if found else []
        return seen

    LISTS = {"get": "element", "remove": None, "size": INTEGER, "indexOf": INTEGER, "contains": BOOLEAN, "isEmpty": BOOLEAN}

    def method(self, kind, name):
        """The signatures of a method, ANY if they can't be known, or None if there is no such method."""
        found, family = [], self.family(kind[1])
        for each in family:
            made = self.java(each)
            if made:
                found += made.methods.get(name, [])
        if found:
            return found
        if name in ("toString", "hashCode", "equals", "getClass", "name", "ordinal", "compareTo"):
            return ANY
        if any(self.java(each) is None and not each.startswith(("java/lang/", "java/io/Serializable")) for each in family):
            if name in self.LISTS and "/util/" in family[0]:
                result = self.LISTS[name]
                result = (kind[2][0] if kind[2] else ANY) if result == "element" else result or ANY
                return [Signature(rest=ANY, returns=[result])]
            return ANY
        return None


# Functions of Lua itself: what they return, as far as it is of use here
def gives(*types):
    return Signature(rest=ANY, returns=types)


OR_NIL = lambda kind: either(kind, NIL)                                                                                     # noqa: E731
LIBRARY = {"tostring": gives(STRING), "tonumber": gives(NUMBER), "type": gives(STRING), "require": gives(ANY), "print": gives(),
           "error": gives(), "select": gives(ANY), "unpack": gives(ANY), "next": gives(ANY, ANY), "pcall": gives(BOOLEAN, ANY, ANY, ANY),
           "getmetatable": gives(ANY), "setmetatable": gives(ANY), "rawget": gives(ANY), "rawset": gives(ANY), "assert": gives(ANY), "pairs": gives(ANY),
           "ipairs": gives(ANY), "rawequal": gives(BOOLEAN), "newrandom": gives(ANY), "loadstring": gives(ANY)}
MEMBERS = {"math": {"floor": gives(INTEGER), "ceil": gives(INTEGER), "random": gives(NUMBER), "pi": NUMBER, "huge": NUMBER,
                    **{name: gives(NUMBER) for name in "sqrt sin cos tan asin acos atan atan2 exp log pow fmod deg rad".split()}},
           "string": {name: gives(STRING) for name in "sub rep format gsub lower upper char reverse".split()},
           "table": {"concat": gives(STRING), "remove": gives(ANY), "insert": gives(), "sort": gives(), "newarray": gives(ANY), "wipe": gives(ANY)},
           "os": {"time": gives(INTEGER), "date": gives(ANY)}, "coroutine": {}, "Events": {}}
MEMBERS["string"].update(len=gives(INTEGER), byte=gives(INTEGER), find=gives(OR_NIL(INTEGER), OR_NIL(INTEGER), ANY, ANY), match=gives(ANY, ANY, ANY),
                         gmatch=gives(ANY), split=gives(ANY), contains=gives(BOOLEAN), trim=gives(STRING))
GLOBALS = {"_G", "__classmetatables"}                                       # tables that Lua itself or the game's Java code creates
NO_RESULT = {"error"}                                                       # these never come back


# ---- the check ----------------------------------------------------------------------------------------------------------------

class Class:
    def __init__(self, name, parents, file, line, is_module=False):
        self.name, self.parents, self.file, self.line, self.fields, self.is_module = name, parents, file, line, {}, is_module


class Checker:
    def __init__(self, folder, game=None, uses=(), any_loop=False):
        self.game, self.any_loop = Game(game), any_loop
        self.problems, self.classes, self.aliases, self.files, self.result = [], {}, {}, {}, {}
        self.annotated = 0
        self.own = {}
        for root in [*map(Path, uses), Path(folder)]:
            for path in [*sorted(root.rglob("*.lua")), *root.parent.glob("registries.lua")]:
                name = path.relative_to(root if path.is_relative_to(root) else root.parent).as_posix()
                self.files[name] = Lua(path.read_text("utf-8"), name)
                self.own[name] = root == Path(folder)
        self.by_module = {name.split("/", 1)[-1][:-4].lower(): name for name in self.files if "/" in name}
        for step in (self.read_classes, self.read_functions, self.check_modules, self.check_words):
            for file in self.files.values():
                step(file)
        self.order()
        for name in self.sorted:
            self.walk(self.files[name])
        self.problems = sorted(set(self.problems), key=lambda each: (each[0], each[1]))

    def say(self, file, line, text):
        if self.own[file.name]:
            self.problems.append((file.name, line, text))

    # -- annotations

    def find(self, name, arguments=()):
        """The type that a name stands for in an annotation."""
        if name in BASIC:
            return BASIC[name]
        if name in self.aliases:
            alias = self.aliases[name]
            if isinstance(alias, str):
                self.aliases[name] = ANY                        # for one that contains itself
                self.aliases[name] = alias = TypeReader(alias, self.find).type()
            return alias
        if name in self.classes:
            return one("class", name)
        if name.startswith("umbrella."):                        # only EmmyLua knows what Umbrella declares
            return ANY
        if name in self.game.names or name in self.game.others:
            return one("java", self.game.names.get(name) or self.game.others[name], arguments)
        if name in self.game.lua or not self.game.known:
            return one("class", name)
        raise ValueError(f"there is no type {name}")

    def type_in(self, file, line, text):
        """The type at the start of a text, and what comes after it."""
        reader = TypeReader(text, self.find)
        try:
            kind, rest = reader.type(), reader.rest()
            if re.match(r"in\b", rest):
                self.say(file, line, 'the description starts with "in". EmmyLua takes that for a part of the type')
            return kind, rest
        except ValueError as problem:
            self.say(file, line, str(problem))
            return ANY, ""

    @staticmethod
    def above(file, line):
        """The comment that ends right above a line: a list of (line, text)."""
        found = []
        while line - 1 in file.comments and file.comments[line - 1][1]:
            line -= 1
            found.insert(0, (line, file.comments[line][0]))
        return found

    def tags(self, file, line):
        return [(at, *re.match(r"---@(\w+)\s*(.*)", text).groups()) for at, text in self.above(file, line) if re.match(r"---@\w", text)]

    def read_classes(self, file):
        """Collects the names of the classes and aliases. Their fields come later, when all names are known."""
        file.used = set()                                       # the lines of the annotations that belong to something
        current = None
        file.declared = []
        for line, (text, alone) in sorted(file.comments.items()):
            match = re.match(r"---@(\w+)\s*(.*)", text)
            if not match:
                if re.match(r"--+\s*@\w", text):
                    self.say(file, line, "an annotation starts with ---@")
                continue
            tag, rest = match.groups()
            if tag == "class":
                match = re.match(r"([\w.]+)(?:\s*:\s*([\w.]+(?:\s*,\s*[\w.]+)*))?(?:\s|$)", rest)
                if not match:
                    self.say(file, line, "can't read this @class")
                    continue
                if match[1] in self.classes or match[1] in self.aliases:
                    self.say(file, line, f"{match[1]} is declared twice")
                current = self.classes[match[1]] = Class(match[1], re.split(r"\s*,\s*", match[2]) if match[2] else [], file, line)
                current.end = line
                file.used.add(line)
            elif tag == "alias":
                name, _, meaning = rest.partition(" ")
                if name in self.classes or name in self.aliases:
                    self.say(file, line, f"{name} is declared twice")
                self.aliases[name] = meaning.strip()
                file.declared.append((line, name))
                file.used.add(line)
            elif tag == "field":
                if not current or current.end != line - 1:
                    self.say(file, line, "this @field belongs to no @class")
                    continue
                current.end = line
                file.used.add(line)
                file.declared.append((line, current, rest))
            elif tag not in ("param", "return", "type", "cast", "generic", "overload", "deprecated", "see", "private", "nodiscard", "vararg", "diagnostic"):
                self.say(file, line, f"there is no annotation @{tag}")

    def read_functions(self, file):
        for line, *what in file.declared:
            if len(what) == 1:
                try:
                    self.find(what[0])
                except ValueError as problem:
                    self.say(file, line, str(problem))
                continue
            made, rest = what
            match = re.match(r"(?:(?:public|private|protected)\s+)?(?:([\w]+)(\??)|\[(.+?)\])\s+(.*)", rest)
            if not match:
                self.say(file, line, "can't read this @field")
                continue
            kind, _ = self.type_in(file, line, match[4])
            if match[3]:
                made.fields[None] = kind
            else:
                if match[1] in made.fields:
                    self.say(file, line, f"{made.name}.{match[1]} is declared twice")
                made.fields[match[1]] = either(kind, NIL) if match[2] else kind
        for each in self.classes.values():
            if each.file is file:
                for parent in each.parents:
                    try:
                        self.find(parent)
                    except ValueError as problem:
                        self.say(file, each.line, str(problem))
        self.bind(file, file.main.body)
        self.bind_module(file)
        self.bind_casts(file)

    def bind(self, file, body, outer_line=None):
        """Joins the annotations with the statements below them, in this block and in those inside it."""
        for node in body:
            # In a function on a single line, they belong to the function and not to what is in it.
            tags = self.tags(file, node.line) if node.line != outer_line else []
            kinds = {tag for _, tag, _ in tags}
            if node.kind in ("local", "assign") and len(node.values) == 1 and node.values[0].kind == "function":
                target = node.variables[0] if node.kind == "local" else node.targets[0]
                self.annotate(file, node, tags, target.name if hasattr(target, "name") else "a function")
            elif kinds & {"param", "return"}:
                self.say(file, node.line, "@param or @return above something that is not a function")
            if node.kind in ("local", "assign") and "type" in kinds:
                line, _, text = next(each for each in tags if each[1] == "type")
                node.declared, _ = self.type_in(file, line, text)
                file.used.add(line)
                if node.kind == "local":
                    node.variables[0].type, node.variables[0].declared = node.declared, True
            if node.kind == "local" and "class" in kinds:
                name = re.match(r"[\w.]+", next(text for _, tag, text in tags if tag == "class"))[0]
                node.variables[0].type, node.variables[0].declared = one("class", name), True
                node.variables[0].made = name
            for inner in self.inner_blocks(node):
                self.bind(file, inner, node.line)

    def bind_module(self, file):
        """A module's own table needs no @class. It gets one here, named after the file, so that a misspelled function is noticed."""
        returned = [each.values[0] for each in file.main.returns if len(each.values) == 1]
        variable = returned[0].variable if len(returned) == 1 and returned[0].kind == "name" else None
        for node in file.main.body:
            if node.kind == "local" and node.variables[0] is variable and not variable.declared and len(node.values) == 1 \
                    and node.values[0].kind == "table":
                name = file.name.split("/", 1)[-1][:-4]
                self.classes[name] = Class(name, [], file, node.line, is_module=True)
                variable.type, variable.declared, variable.made = one("class", name), True, name

    def bind_casts(self, file):
        """A cast counts from its line on. So it goes with the next statement, even if that doesn't use the variable yet."""
        def statements(body):
            for node in body:
                yield node
                for inner in self.inner_blocks(node):
                    yield from statements(inner)

        nodes = sorted(statements(file.main.body), key=lambda node: node.line)
        for line, (text, _) in file.comments.items():
            match = re.match(r"---@cast\s+(\w+)\s+(.*)", text)
            later = [node for node in nodes if node.line > line] if match else []
            uses = (each.variable for node in later for each in self.expressions_in(node) if each.kind == "name" and each.name == match[1])
            variable = next((each for each in uses if each and each.line < line), None)
            if variable:
                later[0].casts = getattr(later[0], "casts", []) + [(variable, self.type_in(file, line, match[2])[0])]
                file.used.add(line)

    def inner_blocks(self, node):
        if node.kind == "if":
            yield from (body for _, body in node.tests)
            if node.other:
                yield node.other
        elif node.kind in ("while", "do", "repeat", "count", "each"):
            yield node.body
        for each in self.expressions_in(node):
            if each.kind == "function":
                yield each.body

    def expressions_in(self, node):
        """Every expression in a statement, but not those in the blocks and functions inside it."""
        waiting = []
        if node.kind == "if":
            waiting += [test for test, _ in node.tests]
        elif node.kind in ("while", "repeat"):
            waiting.append(node.test)
        elif node.kind == "do call":
            waiting.append(node.call)
        else:
            waiting += list(getattr(node, "values", [])) + list(getattr(node, "targets", []))
        while waiting:
            each = waiting.pop()
            yield each
            for name in ("object", "key", "function", "value", "left", "right"):
                part = getattr(each, name, None)
                if isinstance(part, Node):
                    waiting.append(part)
            waiting += getattr(each, "args", [])
            if each.kind == "table":
                waiting += each.list + [value for _, value, _ in each.named] + [part for pair in each.keyed for part in pair]

    def annotate(self, file, node, tags, name):
        """Reads the annotations of a named function, and compares them with its parameters and its results."""
        function = node.values[0]
        function.name = name
        made = Signature(method=function.method)
        have = [(line, tag, text) for line, tag, text in tags if tag in ("param", "return")]
        file.used.update(line for line, _, _ in have)
        params, order = {}, []
        for line, tag, text in have:
            if tag == "param":
                if made.returns:
                    self.say(file, line, "@param comes before @return")
                match = re.match(r"(\w+|\.\.\.)(\??)\s+(.*)", text)
                if not match:
                    self.say(file, line, "can't read this @param")
                    continue
                kind, _ = self.type_in(file, line, match[3])
                params[match[1]] = either(kind, NIL) if match[2] else kind
                order.append(match[1])
            else:
                kind, rest = self.type_in(file, line, text)
                made.returns.append(kind)
                if rest.startswith("..."):
                    made.more = kind
        wanted = [each.name for each in function.params] + (["..."] if function.vararg else [])
        given = [each for each in wanted if not each.startswith("_") or each in params]
        if order != given:
            self.say(file, node.line, f"{name}: @param has ({', '.join(order)}), the function has ({', '.join(given)})")
        gives_back = [each for each in function.returns if each.values]
        if gives_back and not made.returns:
            self.say(file, node.line, f"{name} returns something, but has no @return")
        if made.returns and not gives_back:
            self.say(file, node.line, f"{name} has @return, but returns nothing")
        for variable in function.params:
            variable.type, variable.declared = params.get(variable.name, ANY), True
            made.params.append((variable.name, variable.type))
        made.rest = params.get("...", ANY) if function.vararg else None
        function.signature = made
        self.annotated += bool(have) and self.own[file.name]
        comment = self.above(file, node.line)
        if comment and not all(text.startswith("---") for _, text in comment):
            self.say(file, node.line, f"{name}: every line of the comment above it starts with ---, so that editors show it")

    # -- modules

    def check_modules(self, file):
        file.requires = []
        for line, (text, _) in file.comments.items():
            if re.match(r"---@(param|return|type|cast)\b", text) and line not in file.used:
                self.say(file, line, "this annotation belongs to nothing: it has to be right above its function or variable"
                         if "@cast" not in text else "nothing below this @cast uses the variable")

        def look(body, at_top):
            for node in body:
                for each in self.expressions_in(node):
                    if each.kind == "call" and each.method is None and each.function.kind == "name" and each.function.name == "require" \
                            and not each.function.variable and each.args and each.args[0].kind == "string":
                        self.require(file, each, node, at_top)
                    if each.kind == "function":
                        look(each.body, False)
                for inner in self.inner_blocks(node) if node.kind in ("if", "while", "do", "repeat", "count", "each") else ():
                    look(inner, False)
        look(file.main.body, True)

    SHORT = set("i j x y z dx dy dz id ok _".split())                       # short names that everybody knows
    CODE = re.compile(r"--+\s*(?:(?:local|return|if|for|while|function|elseif)\b.*|end[,;)]*|[\w.:\[\]\"']+\s*=[^=].*|[\w.:]+\(.*\)[;,]?)$")

    def check_words(self, file):
        for variable in file.variables:
            if len(variable.name) < 3 and variable.name not in self.SHORT:
                self.say(file, variable.line, f"{variable.name} says too little. Use a longer name that reads")
        for line, (text, alone) in file.comments.items():
            if alone and self.CODE.match(text) and not text.startswith("---"):
                try:
                    Lua(re.sub(r"^--+", "", text), "a comment")
                except SyntaxError:
                    if not re.match(r"--+\s*end\W*$", text):
                        continue
                self.say(file, line, "code in a comment. Delete it, or say in words what it is about")

    def require(self, file, call, node, at_top):
        name = call.args[0].text.strip("\"'")
        if not call.brackets:
            self.say(file, call.line, f'write require("{name}"), as the wiki does')
        module = self.by_module.get(name.lower())
        if not module:
            if self.game.known and not any(Path(folder, name + ".lua").is_file() for folder in self.game_folders()):
                self.say(file, call.line, f"nothing to require: there is no {name}.lua in the mod or in the game")
            return
        call.module = module
        if self.files[module].name.split("/", 1)[-1][:-4] != name:
            self.say(file, call.line, f"{name} is spelled differently from the file. Linux makes a difference there")
        file.requires.append((module, call.line, at_top))
        here, there = file.name.split("/")[0], module.split("/")[0]
        if there == "client" and here != "client" or there == "server" and here != "server":
            self.say(file, call.line, f"a file in {here} requires one in {there}, which is not there on every side")
        result = self.files[module].main.returns
        if not any(each.values for each in result):
            if node.kind != "do call":
                self.say(file, call.line, f"{module} returns nothing")

    def game_folders(self):
        root = Path(self.game.jar.filename).parent
        root = root if (root / "media").is_dir() else root.parent
        return [root / "media/lua" / each for each in ("shared", "client", "server")]

    def order(self):
        """Sorts the files so that each comes after those that it requires."""
        self.sorted, path = [], []

        def visit(name):
            if name in path:
                circle = path[path.index(name):] + [name]
                self.say(self.files[path[-1]], 1, "these require each other: " + ", ".join(circle))
                return
            if name in self.sorted:
                return
            path.append(name)
            for module, _, at_top in self.files[name].requires:
                if at_top:
                    visit(module)
            path.pop()
            self.sorted.append(name)
        for name in self.files:
            visit(name)

    # -- the code itself

    def walk(self, file):
        self.file, self.function, self.home = file, file.main, None
        for silent in (True, False):                            # the first time only collects the fields that are set further down
            said, self.facts = list(self.problems), frozenset()
            self.block(file.main.body)
            if silent:
                self.problems = said
        self.result[file.name] = self.returned(file)
        for variable in file.variables:
            if variable.reads == 0 and variable.kind == "local" and not variable.name.startswith("_"):
                self.say(file, variable.line, f"{variable.name} is never used")

    def returned(self, file):
        found = [each for each in file.main.returns if each.values]
        return self.type(found[-1].values[0]) if found else NIL

    def block(self, body):
        """Goes through the statements. Returns whether the end of the block can't be reached."""
        before, home, self.home = self.facts, self.home, body
        ends = False
        for node in body:
            if self.statement(node):
                self.facts, ends = before, True
                break
        self.home = home
        return ends

    def branch(self, body, facts):
        """A block that only runs when these facts hold. Returns whether it leaves the function or the loop."""
        before, self.facts = self.facts, self.facts | facts
        ends = self.block(body)
        self.known_in_branch, self.facts = self.facts, before
        return ends

    def statement(self, node):
        kind = node.kind
        for variable, cast in getattr(node, "casts", []):
            variable.type = cast
        if kind == "local":
            self.local(node)
        elif kind == "assign":
            self.assign(node)
        elif kind == "do call":
            self.call(node.call)
            return node.call.method is None and node.call.function.kind == "name" and node.call.function.name in NO_RESULT
        elif kind == "return":
            self.give(node)
            return True
        elif kind == "break":
            return True
        elif kind == "do":
            return self.block(node.body)
        elif kind == "if":
            all_end, ways_on = True, []                         # what is known at the end of each branch that goes on after the "if"
            for test, body in node.tests:
                self.type(test)
                all_end = self.branch(body, self.when(test, True)) and all_end
                if not self.ends(body):
                    ways_on.append(self.known_in_branch)
                self.facts |= self.when(test, False)
            all_end = self.branch(node.other or [], frozenset()) and all_end
            if not self.ends(node.other or []):
                ways_on.append(self.known_in_branch)
            if ways_on:
                self.facts = frozenset.intersection(*ways_on)
            return all_end
        elif kind in ("while", "repeat"):
            if kind == "while":
                self.type(node.test)
                self.branch(node.body, self.when(node.test, True))
            else:
                self.branch(node.body, frozenset())
                self.type(node.test)
        elif kind == "count":
            for each in node.values:
                self.fits(self.type(each), NUMBER, each.line, "the limit of a loop")
            node.variables[0].type = either(*(self.type(each) for each in node.values[::2]))
            self.branch(node.body, frozenset())
        elif kind == "each":
            self.each(node)
            self.branch(node.body, frozenset())
        return False

    def ends(self, body):
        if not body:
            return False
        last = body[-1]
        if last.kind in ("return", "break"):
            return True
        if last.kind == "if" and last.other is not None:
            return all(self.ends(each) for _, each in last.tests) and self.ends(last.other)
        return last.kind == "do" and self.ends(last.body) or last.kind == "do call" and last.call.method is None \
            and last.call.function.kind == "name" and last.call.function.name in NO_RESULT

    def each(self, node):
        call = node.values[0]
        for each in node.values:
            self.type(each)
        key, value = ANY, ANY
        if call.kind == "call" and call.method is None and call.function.kind == "name" and call.function.name in ("pairs", "ipairs") and call.args:
            table = self.quiet(call.args[0])
            if call.function.name == "ipairs" and not self.any_loop:
                self.say(self.file, node.line, "write this loop with for i = 1, #list do")
            self.not_nil(call.args[0], table, "goes through")
            found = [each for each in table if isinstance(each, tuple)]
            if found and all(each[0] in ("list", "map", "nil") for each in found):
                lists = [each for each in found if each[0] != "nil"]
                key = either(*(INTEGER if each[0] == "list" else each[1] for each in lists)) if lists else ANY
                value = either(*(each[-1] for each in lists)) if lists else ANY
        for variable, kind in zip(node.variables, (key, value, ANY)):
            variable.type = kind

    def values(self, nodes, count, wanted=()):
        """The types of a list of expressions, stretched to a number of values as Lua does."""
        found = []
        for n, node in enumerate(nodes):
            want = wanted[n] if n < len(wanted) else None
            if n == len(nodes) - 1 and node.kind in ("call", "..."):
                more = self.call(node) if node.kind == "call" else None
                if more is None:
                    more = [ANY] * max(count - n, 1)
                found += more
            else:
                found.append(self.type(node, want))
        return (found + [NIL] * count)[:max(count, len(found) if count == 0 else count)]

    def local(self, node):
        declared = getattr(node, "declared", None)
        if node.named:                                          # the function may call itself
            node.variables[0].type = frozenset([node.values[0].signature])
        kinds = self.values(node.values, len(node.variables), [declared] if declared else ())
        for n, variable in enumerate(node.variables):
            if variable.declared:
                if getattr(variable, "made", None):
                    self.fields_of(node.values, variable.made)
                elif node.values:
                    self.fits(kinds[n], variable.type, node.line, f"what {variable.name} starts with")
                    self.learn((variable,), kinds[n])
            elif not node.named:
                variable.type, variable.home = kinds[n] if node.values else NIL, self.home

    def fields_of(self, values, name):
        """The table that a class starts with: its named entries are fields too."""
        if values and values[0].kind == "table":
            for field, value, _ in values[0].named:
                self.classes[name].fields.setdefault(field, self.type(value))

    def assign(self, node):
        declared = getattr(node, "declared", None)
        targets = node.targets
        wanted = []
        for target in targets:
            wanted.append(declared or (self.place(target) if target.kind != "name" else target.variable.type if target.variable and target.variable.declared else None))
        if node.named or len(node.values) == 1 and node.values[0].kind == "function":
            self.define(targets[0], node)
        kinds = self.values(node.values, len(targets), wanted)
        for n, target in enumerate(targets):
            self.store(target, kinds[n], declared, node)

    def owner(self, target):
        """The class of the mod whose table this is a field of, if it is the table that the class was declared for."""
        thing = target.object
        if thing.kind == "name" and thing.variable and getattr(thing.variable, "made", None):
            return self.classes[thing.variable.made]
        return None

    def define(self, target, node):
        """A function that becomes a field, before its body is looked at: it may call itself."""
        if target.kind == "member" and hasattr(node.values[0], "signature"):
            made = self.owner(target)
            if made:
                if target.name in made.fields and not self.same_function(made.fields[target.name], node):
                    self.say(self.file, node.line, f"{made.name}.{target.name} is defined twice")
                made.fields[target.name] = frozenset([node.values[0].signature])

    @staticmethod
    def same_function(kind, node):
        return node.values[0].signature in kind

    def place(self, target):
        """What a field or an entry may hold, or None if nothing is declared about it."""
        if target.kind == "member":
            made = self.owner(target)
            if made:
                return made.fields.get(target.name)
            for each in self.type(target.object):
                if isinstance(each, tuple) and each[0] == "class":
                    return self.field(each[1], target.name)
        elif target.kind == "index":
            for each in self.type(target.object):
                if isinstance(each, tuple) and each[0] in ("list", "map"):
                    return each[-1]
        return None

    def store(self, target, kind, declared, node):
        line = target.line
        if target.kind == "name":
            if target.variable is None:
                if target.name not in self.game.lua or not self.game.known:
                    self.say(self.file, line, f"{target.name} is a global. Use a local, or a module that other files require")
            elif target.variable.declared:
                self.fits(kind, target.variable.type, line, f"what {target.name} gets")
            elif target.variable.type is not None:
                straight = getattr(target.variable, "home", None) is self.home
                target.variable.type = kind if straight else either(target.variable.type, kind)
            self.learn(self.path(target), kind)
            return
        if target.kind == "index" and target.object.kind == "name" and target.object.name == "_G" and not target.object.variable:
            value, key = node.values[0], target.key
            is_class = value.kind == "name" and key.kind == "member" and key.name == "Type" and key.object.kind == "name" and key.object.name == value.name
            is_function = value.kind == "name" and key.kind == "name" and key.variable and key.name.isupper()
            if not is_class and not is_function:
                self.say(self.file, line, "this makes a global. Only what the game looks up by its name may do that: _G[Class.Type] = Class "
                                          "or _G[FUNCTION_NAME] = aFunction")
            self.type(target.key)
            return
        if target.kind == "index":
            key = self.type(target.key)
            holder = self.type(target.object)
            self.not_nil(target.object, holder, "sets an entry of")
            for each in holder:
                if isinstance(each, tuple) and each[0] == "map":
                    self.fits(key, each[1], line, "the key")
                    self.fits(kind, either(each[2], NIL), line, "the entry")
                elif isinstance(each, tuple) and each[0] == "list":
                    self.fits(key, INTEGER, line, "the key")
                    self.fits(kind, either(each[1], NIL), line, "the entry")
            return
        made = self.owner(target)
        if made:
            if target.name not in made.fields:
                made.fields[target.name] = declared or kind
            elif not declared and not (node.values and hasattr(node.values[0], "signature")):
                self.fits(kind, made.fields[target.name], line, f"what {target.name} gets")
            return
        holder = self.type(target.object)
        self.not_nil(target.object, holder, "sets a field of")
        for each in holder:
            if isinstance(each, tuple) and each[0] == "class" and each[1] in self.classes:
                field = self.field(each[1], target.name)
                if field is None:
                    self.say(self.file, line, f"{each[1]} has no field {target.name}")
                else:
                    self.fits(kind, field, line, f"what {target.name} gets")
        self.learn(self.path(target), kind)

    def give(self, node):
        signature = getattr(self.function, "signature", None)
        wanted = signature.returns if signature else []
        kinds = self.values(node.values, 0, wanted)
        if signature is None or self.function.kind != "function":
            return
        if len(kinds) > len(wanted) and not signature.more and not (node.values and node.values[-1].kind in ("call", "...")):
            self.say(self.file, node.line, f"{self.function.name} returns {len(kinds)} values here, but @return is there {len(wanted)} times")
        for n, want in enumerate(wanted):
            have = kinds[n] if n < len(kinds) else NIL
            self.fits(have, want, node.line, f"what {self.function.name} returns" + (f" as number {n + 1}" if n else ""))

    # -- expressions

    def type(self, node, want=None):
        kind = node.kind
        if kind == "name":
            return self.name(node)
        if kind == "call":
            found = self.call(node)
            return ANY if found is None else found[0] if found else NIL
        if kind == "member":
            return self.member(node)
        if kind == "index":
            holder, key = self.type(node.object), self.type(node.key)
            self.not_nil(node.object, holder, "reads an entry of")
            found = []
            for each in holder:
                if isinstance(each, Signature) or each[0] == "any":
                    return ANY
                if each[0] in ("list", "map"):
                    if each[0] == "map":
                        self.fits(key, each[1], node.line, "the key")
                    found.append(each[-1])
                elif each[0] == "shape":
                    place = int(node.key.text) - 1 if node.key.kind == "number" and node.key.text.isdigit() else None
                    found += [each[2][place]] if place is not None and place < len(each[2]) else [value for _, value in each[1]] + list(each[2]) or [ANY]
                elif each[0] == "class" and each[1] in self.classes and None in self.classes[each[1]].fields:
                    found.append(self.classes[each[1]].fields[None])
                elif each[0] != "nil":
                    found.append(ANY)
            return self.known(node, either(*found)) if found else ANY
        if kind == "function":
            return self.closure(node, want)
        if kind == "table":
            return self.table(node, want)
        if kind == "brackets":
            return self.type(node.value, want)
        if kind == "binary":
            return self.binary(node, want)
        if kind == "unary":
            value = self.type(node.value)
            if node.sign == "#":
                self.not_nil(node.value, value, "takes the length of")
            return BOOLEAN if node.sign == "not" else INTEGER if node.sign == "#" else INTEGER if value == INTEGER else NUMBER
        if kind == "number":
            return NUMBER if re.search(r"\.|[eE]", node.text) and not node.text.lower().startswith("0x") else INTEGER
        if kind == "string":
            return one("text", node.text[1:-1]) if node.text[0] in "\"'" else STRING
        return BASIC.get(kind, ANY) if kind != "..." else ANY

    def name(self, node):
        variable = node.variable
        if variable:
            variable.reads += 1
            if variable.kind == "self" and variable.type is None:
                variable.type = ANY
            return self.known(node, variable.type or ANY)
        name = node.name
        if name in LIBRARY:
            return frozenset([LIBRARY[name]])
        if name in self.game.functions:
            found = self.game.functions[name]
            return frozenset(found) if len(found) == 1 else ANY
        if name in self.game.names:
            return one("static", self.game.names[name])
        if self.game.known and name not in self.game.lua and name not in MEMBERS and name not in GLOBALS:
            self.say(self.file, node.line, f"neither the mod nor the game has {name}")
        return ANY

    def path(self, node):
        """Something that names the same value for as long as nothing is assigned to it: a variable, or a field of one."""
        if node.kind == "name":
            return (node.variable or node.name,)
        if node.kind == "member":
            before = self.path(node.object)
            return before + (node.name,) if before else None
        if node.kind == "index" and node.key.kind in ("string", "number"):
            before = self.path(node.object)
            return before + ("[" + node.key.text,) if before else None
        if node.kind == "index" and node.key.kind == "name" and node.key.variable:
            before = self.path(node.object)
            return before + (node.key.variable,) if before else None
        return self.path(node.value) if node.kind == "brackets" else None

    def forget(self, path):
        if path:
            self.facts = frozenset(each for each in self.facts if each[0][:len(path)] != path and path[0] not in each[0][1:])

    def known(self, node, kind):
        """Leaves out what the conditions and assignments before this place rule out."""
        path = self.path(node)
        if not path:
            return kind
        if (path, "other") in self.facts:
            return ANY
        if (path, "true") in self.facts:
            return kind - NIL - FALSE or ANY
        if (path, "there") in self.facts:
            return kind - NIL or ANY
        return kind

    def learn(self, path, kind):
        """After an assignment: a value that can't be nil makes the variable or the field known, although nil is allowed there."""
        self.forget(path)
        if path and kind and kind != ANY and ("nil",) not in kind:
            self.facts |= {(path, "there")}

    def when(self, test, true):
        """What is known if a condition is true, or if it is false: (path, "there") for not nil, (path, "true") for neither nil nor
        false, (path, "other") for a test of its type."""
        if test.kind == "brackets":
            return self.when(test.value, true)
        if test.kind == "unary" and test.sign == "not":
            return self.when(test.value, not true)
        if test.kind == "binary" and test.sign in ("and", "or"):
            left, right = self.when(test.left, true), self.when(test.right, true)
            return left | right if (test.sign == "and") == true else left & right
        if test.kind == "binary" and test.sign in ("==", "~="):
            sides = (test.left, test.right), (test.right, test.left)
            for this, other in sides:
                if other.kind == "nil":
                    path = self.path(this)
                    return frozenset([(path, "there")]) if path and (test.sign == "~=") == true else frozenset()
            if (test.sign == "==") == true:
                facts = [(self.path(this), "there") for this, other in sides if self.path(this) and ("nil",) not in self.quiet(other) and self.quiet(other) != ANY]
                kinds = [(self.path(this.args[0]), "other") for this, other in sides if this.kind == "call" and this.method is None
                         and this.function.kind == "name" and this.function.name == "type" and this.args and self.path(this.args[0])]
                return frozenset(facts + kinds)
            return frozenset()
        if test.kind == "binary" and test.sign in ("<", ">", "<=", ">="):
            return frozenset()
        if test.kind == "call" and test.method is None and test.function.kind == "name" and test.function.name == "instanceof" and true:
            path = self.path(test.args[0])
            return frozenset([(path, "other"), (path, "there")]) if path else frozenset()
        path = self.path(test)
        if not path or not true:
            return frozenset()
        return frozenset([(path[:n], "there") for n in range(1, len(path))] + [(path, "there"), (path, "true")])

    def quiet(self, node):
        """The type of an expression that was looked at already, without saying anything twice."""
        said, self.problems = self.problems, []
        kind = self.type(node)
        self.problems = said
        return kind

    def not_nil(self, node, kind, what):
        if ("nil",) in kind and kind != NIL:
            self.say(self.file, node.line, f"{what} {self.words(node)}, which can be nil")

    def words(self, node):
        if node.kind == "name":
            return node.name
        if node.kind == "member":
            return self.words(node.object) + "." + node.name
        if node.kind == "index":
            return self.words(node.object) + "[...]"
        if node.kind == "call":
            return (self.words(node.object) + ":" + node.method if node.method else self.words(node.function)) + "()"
        return "this"

    def field(self, name, field):
        """The type of a field, with those of the parents. ANY if a parent belongs to the game, None if there is no such field."""
        made = self.classes.get(name)
        if not made:
            return ANY
        if field in made.fields:
            return made.fields[field]
        for parent in made.parents:
            found = self.field(parent, field)
            if found is not None:
                return found
        return None

    def member(self, node):
        thing = node.object
        if thing.kind == "name" and not thing.variable and thing.name in MEMBERS:
            found = MEMBERS[thing.name].get(node.name)
            return ANY if found is None else frozenset([found]) if isinstance(found, Signature) else found
        kind = self.type(thing)
        self.not_nil(thing, kind, f"reads {node.name} of")
        found = []
        for each in kind:
            if isinstance(each, Signature) or each[0] in ("any", "table", "map"):
                return each[2] if not isinstance(each, Signature) and each[0] == "map" else ANY
            if each[0] == "class":
                field = self.field(each[1], node.name)
                if field is None:
                    self.say(self.file, node.line, f"{each[1]} has no field {node.name}")
                    return ANY
                found.append(field)
            elif each[0] == "shape":
                fields = dict(each[1])
                if node.name not in fields:
                    return ANY
                found.append(fields[node.name])
            elif each[0] == "static":
                found.append(self.static(each[1], node))
            elif each[0] == "java":
                self.say(self.file, node.line, f"Lua can't read {node.name} of a {show([each])}: only its methods")
                return ANY
            elif each[0] != "nil":
                self.say(self.file, node.line, f"reads {node.name} of a {show([each])}")
                return ANY
        return self.known(node, either(*found)) if found else ANY

    def static(self, name, node):
        for each in self.game.family(name):
            made = self.game.java(each)
            if made and node.name in made.fields:
                return made.fields[node.name]
            if made and node.name in made.methods:
                return frozenset(made.methods[node.name]) if len(made.methods[node.name]) == 1 else ANY
        if node.name == "new":
            return frozenset([Signature(rest=ANY, returns=[one("java", name, ())])])
        if node.name != "class":
            self.say(self.file, node.line, f"{re.split(r'[/$]', name)[-1]} has no {node.name}")
        return ANY

    def table(self, node, want):
        """A table as it is written down. If a type is wanted, its fields are compared with that."""
        wishes = {}
        entry = None
        for each in want or ():
            if isinstance(each, tuple) and each[0] == "class" and each[1] in self.classes:
                wishes = {name: self.field(each[1], name) for name, _, _ in node.named}
            elif isinstance(each, tuple) and each[0] in ("list", "map"):
                entry = each[-1]
        fields = tuple((name, self.type(value, wishes.get(name) or entry)) for name, value, _ in node.named)
        items = [self.type(value, entry) for value in node.list]
        for key, value in node.keyed:
            self.type(key)
            items.append(self.type(value, entry))
        return one("shape", fields, tuple(items))

    def binary(self, node, want):
        sign = node.sign
        left = self.type(node.left, want if sign == "or" else None)
        if sign in ("and", "or"):
            before = self.facts
            self.facts = before | self.when(node.left, sign == "and")
            right = self.type(node.right, want)
            self.facts = before
            return either(left & (NIL | FALSE), right) if sign == "and" else either(left - NIL - FALSE, right)
        right = self.type(node.right)
        if sign in ("==", "~=", "<", ">", "<=", ">="):
            if sign not in ("==", "~="):
                self.not_nil(node.left, left, "compares")
                self.not_nil(node.right, right, "compares")
            return BOOLEAN
        for side, kind in ((node.left, left), (node.right, right)):
            self.not_nil(side, kind, "calculates with" if sign != ".." else "joins")
            if sign == ".." and BOOLEAN & kind:
                self.say(self.file, node.line, f"joins {self.words(side)}, which can be a boolean")
        if sign == "..":
            return STRING
        whole = left == INTEGER and right == INTEGER and sign in "+-*%"
        return INTEGER if whole else ANY if ANY in (left, right) and sign in "+-*%" else NUMBER

    def closure(self, node, want):
        """A function inside an expression. Its parameters have the types that are wanted there."""
        wanted = next((each for each in want or () if isinstance(each, Signature)), None)
        signature = getattr(node, "signature", None)
        if not signature:
            signature = Signature(method=node.method, rest=ANY if node.vararg else None)
            for n, variable in enumerate(node.params):
                if variable.type is None:
                    variable.type = wanted.params[n][1] if wanted and n < len(wanted.params) else wanted.rest if wanted and wanted.rest else ANY
                signature.params.append((variable.name, variable.type))
            if wanted:
                signature.returns = wanted.returns
            else:
                signature.returns, signature.more = [ANY], ANY
        if node.method and node.me.type is None:
            node.me.type = getattr(node, "owner", None) or ANY
        before, self.function, facts = self.function, node, self.facts
        self.facts = frozenset(each for each in facts if not getattr(each[0][0], "changes", False))     # it can run much later
        node.checked = signature
        ends = self.block(node.body)
        if hasattr(node, "signature") and signature.returns and ("nil",) not in signature.returns[0] and signature.returns[0] != ANY and not ends:
            self.say(self.file, node.last, f"{node.name} can end here without returning anything")
        self.function, self.facts = before, facts
        return frozenset([signature])

    def call(self, node):
        """Checks a call. Returns the types of its results, or None if they are not known."""
        self.style(node)
        if node.method:
            thing = self.type(node.object)
            self.not_nil(node.object, thing, f"calls {node.method} of")
            thing -= NIL
            results = []
            for each in thing:
                if not isinstance(each, Signature) and each[0] == "class" and each[1] in self.classes:
                    field = self.field(each[1], node.method)
                    if field is None:
                        self.say(self.file, node.line, f"{each[1]} has no function {node.method}")
                        field = ANY
                    results.append(self.invoke(node, field, thing))
                elif not isinstance(each, Signature) and each[0] == "java":
                    results.append(self.java_call(node, each))
                elif not isinstance(each, Signature) and each[0] in ("string", "text"):
                    found = MEMBERS["string"].get(node.method)
                    results.append(self.invoke(node, frozenset([found]) if found else ANY, None))
                else:
                    results.append(self.invoke(node, ANY, None))
            results = results or [self.invoke(node, ANY, None)]
            if any(each is None for each in results):
                return None
            longest = max(map(len, results))
            return [either(*(each[n] if n < len(each) else NIL for each in results)) for n in range(longest)]
        function = node.function
        if hasattr(node, "module"):
            return [self.result.get(node.module, ANY)]
        kind = self.type(function)
        self.not_nil(function, kind, "calls")
        found = self.invoke(node, kind - NIL, None)
        if function.kind == "name" and not function.variable and node.args:
            first = node.args[0]
            if function.name == "setmetatable":
                return [self.quiet(first)]
        if function.kind == "member" and function.object.kind == "name" and function.object.name == "math" and function.name in ("min", "max", "abs"):
            kinds = [self.quiet(each) for each in node.args]
            return [INTEGER if all(each == INTEGER for each in kinds) else ANY if ANY in kinds else NUMBER]
        return found

    def style(self, node):
        function = node.function if node.method is None else None
        if function and function.kind == "member" and function.name == "insert" and function.object.kind == "name" and function.object.name == "table" \
                and len(node.args) == 2 and not self.any_loop:
            self.say(self.file, node.line, "write list[#list + 1] = value for table.insert")

    def invoke(self, node, kind, thing):
        """Compares the arguments with a function's parameters. "thing" is what the method was called on."""
        signature = next(iter(kind)) if len(kind) == 1 and isinstance(next(iter(kind)), Signature) else None
        if not signature:
            for each in node.args:
                self.type(each)
            return None
        params = list(signature.params)
        if thing is not None and not signature.method and params:           # object:name(...) for a function with an ordinary first parameter
            self.fits(thing, params.pop(0)[1], node.line, "what it is called on")
        elif thing is None and signature.method and node.method is None:    # Class.name(object, ...)
            params.insert(0, ("self", ANY))
        name = self.words(node)[:-2]
        kinds = self.values(node.args, 0, [each[1] for each in params])
        open_end = bool(node.args) and node.args[-1].kind in ("call", "...")
        if len(kinds) > len(params) and signature.rest is None and not open_end:
            self.say(self.file, node.line, f"{name} gets {len(kinds)} arguments, but it has {len(params)} parameters")
        for n, (param, want) in enumerate(params):
            if n < len(kinds):
                self.fits(kinds[n], want, node.line, f"{param} of {name}")
            elif ("nil",) not in want and want != ANY and not open_end:
                self.say(self.file, node.line, f"{name} needs {param}")
        return None if signature.more is not None else list(signature.returns)

    def java_call(self, node, kind):
        found = self.game.method(kind, node.method)
        kinds = self.values(node.args, 0)
        if found is None:
            self.say(self.file, node.line, f"{show([kind])} has no method {node.method}")
            return None
        if found == ANY:
            return None
        count = len(kinds)
        if not (node.args and node.args[-1].kind in ("call", "...")) and not any(each.rest for each in found):
            fitting = [each for each in found if len(each.params) == count]
            if not fitting:
                sizes = " or ".join(map(str, sorted({len(each.params) for each in found})))
                self.say(self.file, node.line, f"{show([kind])}:{node.method} takes {sizes} arguments, not {count}")
            elif not any(all(self.accepts(want, have - NIL or want) for have, (_, want) in zip(kinds, each.params)) for each in fitting):
                self.say(self.file, node.line, f"{show([kind])}:{node.method} doesn't take ({', '.join(map(show, kinds))})")
            found = fitting or found
        results = {each.returns[0] if each.returns else NIL for each in found}
        if len(results) == 1:
            result = results.pop()
            return [] if result == NIL else [result]
        return [either(*results)]

    # -- does one type fit another

    def fits(self, have, want, line, what):
        if want is None or self.accepts(want, have):
            return
        self.say(self.file, line, f"{what} is {show(have)}, but it should be {show(want)}")

    def accepts(self, want, have):
        if want == ANY or have == ANY or not have:
            return True
        return all(any(self.one_accepts(each, given) for each in want) for given in have)

    def one_accepts(self, want, have):
        if want == have:
            return True
        want_kind = "fun" if isinstance(want, Signature) else want[0]
        have_kind = "fun" if isinstance(have, Signature) else have[0]
        if "any" in (want_kind, have_kind):
            return True
        if want_kind in ("fun", "function"):
            return have_kind in ("fun", "function")
        if want_kind in ("number", "integer"):          # the game's Lua has one kind of number, so "integer" is only a hint
            return have_kind in ("number", "integer")
        if want_kind == "string":
            return have_kind == "text"
        if want_kind == "table":
            return have_kind in ("shape", "list", "map", "class", "static")
        if have_kind == "table":
            return want_kind in ("list", "map", "class")
        if want_kind == "list":
            if have_kind == "list":
                return self.accepts(want[1], have[1])
            return have_kind == "shape" and not have[1] and all(self.accepts(want[1], each) for each in have[2])
        if want_kind == "map":
            if have_kind == "map":
                return self.accepts(want[1], have[1]) and self.accepts(want[2], have[2])
            if have_kind == "list":
                return self.accepts(want[1], INTEGER) and self.accepts(want[2], have[1])
            return have_kind == "shape" and all(self.accepts(want[2], each) for each in [kind for _, kind in have[1]] + list(have[2]))
        if want_kind == "class":
            if have_kind == "shape":
                return self.has_fields(want[1], have)
            return have_kind == "class" and self.descends(have[1], want[1])
        if want_kind == "java":
            return have_kind == "java" and (want[1] in self.game.family(have[1]) or "java/util/" in want[1] and "java/util/" in have[1])
        return False

    def has_fields(self, name, shape):
        made = self.classes.get(name)
        if not made:
            return True
        fields = dict(shape[1])
        needed = {field for each in self.ancestors(name) for field, kind in each.fields.items() if field and ("nil",) not in kind and kind != ANY}
        return needed <= set(fields) and all(self.field(name, field) is not None and self.accepts(self.field(name, field), kind) for field, kind in fields.items())

    def ancestors(self, name):
        made = self.classes.get(name)
        return [made] + [each for parent in made.parents for each in self.ancestors(parent)] if made else []

    def descends(self, name, wanted):
        if name == wanted:
            return True
        parents = self.classes[name].parents if name in self.classes else [self.game.parents[name]] if name in self.game.parents else []
        return any(self.descends(each, wanted) for each in parents) or name not in self.classes and name not in self.game.parents and wanted not in self.classes


def ask_emmylua(folder):
    """What EmmyLua has to say about the mod: a list of (file, line, text), or None if it is not there."""
    program, root = shutil.which("emmylua_check"), Path(folder).resolve()
    while not (root / ".emmyrc.json").is_file():
        if root == root.parent:
            return None
        root = root.parent
    if not program or not os.environ.get("PZ_UMBRELLA"):
        return None
    result = subprocess.run([program, "-f", "json", str(root)], capture_output=True, text=True, encoding="utf-8")
    output = result.stdout[result.stdout.find("["):result.stdout.rfind("]") + 1]
    if not output:
        return [(".emmyrc.json", 1, "EmmyLua stopped: " + (result.stdout + result.stderr).strip()[-300:])]
    found = []
    for file in json.loads(output):
        for each in file["diagnostics"]:
            # Umbrella 42.23.0 says that getText needs two arguments. The game's Java function takes one or more.
            if each["code"] != "missing-parameter" or not each["message"].endswith("missing parameter: args"):
                name = file["file"].replace("\\", "/").split("/media/")[-1].removeprefix("lua/")
                found.append((name, each["range"]["start"]["line"] + 1, f"{each['message'].strip()} (EmmyLua: {each['code']})"))
    return sorted(found)


def check(folder, game=None, uses=(), any_loop=False):
    """Returns the problems as lines of text, and one line that says what was looked at."""
    try:
        found = Checker(folder, game, uses, any_loop)
    except SyntaxError as problem:
        return [str(problem)], "stopped"
    own = [file for name, file in found.files.items() if found.own[name]]
    named = sum(hasattr(each, "signature") for file in own for each in file.functions)
    text = f"{len(own)} files, {named} named functions, {found.annotated} of them with annotations, " \
           f"{sum(each.file in own and not each.is_module for each in found.classes.values())} classes" + ("" if game else ". Without the game's names and types")
    others = ask_emmylua(folder)
    text += ". Without EmmyLua" if others is None else ". EmmyLua agrees" if not others else ""
    return [f"{name}:{line}: {problem}" for name, line, problem in found.problems + (others or [])], text


def main():
    arguments, folders, game, uses, any_loop = sys.argv[1:], [], None, [], False
    while arguments:
        word = arguments.pop(0)
        if word == "--game":
            game = arguments.pop(0)
        elif word == "--uses":
            uses.append(arguments.pop(0))
        elif word == "--any-loop":
            any_loop = True
        else:
            folders.append(word)
    if len(folders) != 1 or not Path(folders[0]).is_dir():
        sys.exit(__doc__)
    problems, text = check(folders[0], game, uses, any_loop)
    print(*problems, sep="\n", end="\n" if problems else "")
    print(text)
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
