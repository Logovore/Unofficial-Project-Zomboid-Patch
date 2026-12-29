import java.io.*;
import java.lang.reflect.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.*;
import java.util.jar.*;

/**
 * Test tool only, never part of the mod. Runs Lua files in the game's own Lua interpreter, read from
 * projectzomboid.jar. No game is started.
 *
 * The Lua files get these functions:
 *   print(text)      writes a line
 *   require(name)    loads name.lua from the first of the folders that has it, once, and returns what it returns, like the game does
 *   load(path)       runs a Lua file, each time it is called
 *
 * usage: java LuaHost <projectzomboid.jar> <folder with Lua>[;<folder>...] <file.lua>...
 */
public class LuaHost {
    /** The game is built for a newer Java than most machines have. Its classes run on an older one too. */
    static class GameLoader extends ClassLoader {
        final JarFile jar;
        final int newest = Runtime.version().feature() + 44;

        GameLoader(File file) throws IOException {
            super(ClassLoader.getPlatformClassLoader());
            jar = new JarFile(file);
        }

        @Override
        protected Class<?> findClass(String name) throws ClassNotFoundException {
            JarEntry entry = jar.getJarEntry(name.replace('.', '/') + ".class");
            if (entry == null) throw new ClassNotFoundException(name);
            try (InputStream in = jar.getInputStream(entry)) {
                byte[] b = in.readAllBytes();
                int major = ((b[6] & 255) << 8) | (b[7] & 255);
                if (major > newest) {
                    b[6] = (byte) (newest >> 8);
                    b[7] = (byte) newest;
                }
                return defineClass(name, b, 0, b.length);
            } catch (IOException e) {
                throw new ClassNotFoundException(name, e);
            }
        }
    }

    static class LuaError extends RuntimeException {
        LuaError(String message) {
            super(message, null, false, false);
        }
    }

    interface Call { Object run(List<Object> args) throws Exception; }

    static GameLoader game;
    static final PrintStream out = new PrintStream(new FileOutputStream(FileDescriptor.out), true, StandardCharsets.UTF_8);
    static Object env, thread;
    static Method compile, pcall;
    static final Map<String, Object> loaded = new HashMap<>();

    static Class<?> type(String name) throws Exception {
        return Class.forName(name, true, game);
    }

    static Object staticField(Class<?> owner, String name) throws Exception {
        Field f = owner.getDeclaredField(name);
        f.setAccessible(true);
        return f.get(null);
    }

    static void setField(Class<?> owner, Object target, String name, Object value) throws Exception {
        Field f = owner.getDeclaredField(name);
        f.setAccessible(true);
        f.set(target, value);
    }

    /** A Java function that Lua can call. */
    static void define(String name, Call body) throws Exception {
        Class<?> function = type("se.krka.kahlua.vm.JavaFunction"), frame = type("se.krka.kahlua.vm.LuaCallFrame");
        Method get = frame.getMethod("get", int.class), push = frame.getMethod("push", Object.class);
        Object f = Proxy.newProxyInstance(game, new Class<?>[]{function}, (self, method, args) -> {
            switch (method.getName()) {
                case "hashCode": return System.identityHashCode(self);
                case "equals": return self == args[0];
                case "toString": return name;
                default:
            }
            List<Object> values = new ArrayList<>();
            for (int i = 0; i < (Integer) args[1]; i++) values.add(get.invoke(args[0], i));
            Object result;
            try {
                result = body.run(values);
            } catch (LuaError e) {
                throw e;
            } catch (Throwable e) {
                Throwable cause = e;
                while (cause.getCause() != null) cause = cause.getCause();
                throw new LuaError(name + ": " + cause);
            }
            if (result == null) return 0;
            push.invoke(args[0], result);
            return 1;
        });
        type("se.krka.kahlua.vm.KahluaTable").getMethod("rawset", Object.class, Object.class).invoke(env, name, f);
    }

    /** Runs a Lua file and returns what it returns. */
    static Object run(Path file) throws Exception {
        String code = new String(Files.readAllBytes(file), StandardCharsets.UTF_8);
        Object[] result;
        try {
            result = (Object[]) pcall.invoke(thread, compile.invoke(null, code, file.getFileName().toString(), env), new Object[0]);
        } catch (InvocationTargetException e) {
            result = new Object[]{false, e.getCause()};
        }
        if (result[0] != Boolean.TRUE) {
            Object last = result[result.length - 1];
            throw last instanceof LuaError ? (LuaError) last : new LuaError("LUA ERROR in " + file + ": " + Arrays.toString(result));
        }
        return result.length > 1 ? result[1] : null;
    }

    static Object require(String[] folders, String name) throws Exception {
        String key = name.toLowerCase(Locale.ROOT);
        if (loaded.containsKey(key)) return loaded.get(key);
        loaded.put(key, null);
        for (String folder : folders) {
            Path file = Paths.get(folder, name + ".lua");
            if (Files.exists(file)) {
                loaded.put(key, run(file));
                return loaded.get(key);
            }
        }
        out.println("MISSING " + name);
        return null;
    }

    public static void main(String[] args) throws Exception {
        game = new GameLoader(new File(args[0]));
        String[] folders = args[1].split(";");
        Class<?> platformType = type("se.krka.kahlua.vm.Platform"), tableType = type("se.krka.kahlua.vm.KahluaTable");
        Class<?> threadType = type("se.krka.kahlua.vm.KahluaThread");
        Object platform = staticField(type("zombie.Lua.LuaManager"), "platform");
        env = platformType.getMethod("newEnvironment").invoke(platform);
        thread = threadType.getConstructor(platformType, tableType).newInstance(platform, env);
        setField(threadType, thread, "debugOwnerThread", Thread.currentThread());
        setField(type("zombie.Lua.LuaManager"), null, "env", env);
        setField(type("zombie.Lua.LuaManager"), null, "thread", thread);
        compile = type("se.krka.kahlua.luaj.compiler.LuaCompiler").getMethod("loadstring", String.class, String.class, tableType);
        pcall = threadType.getMethod("pcall", Object.class, Object[].class);

        define("print", a -> { out.println(a.isEmpty() ? "" : a.get(0)); return null; });
        define("require", a -> require(folders, (String) a.get(0)));
        define("load", a -> run(Paths.get((String) a.get(0))));
        for (int i = 2; i < args.length; i++) run(Paths.get(args[i]));
    }
}
