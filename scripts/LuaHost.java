import java.io.*;
import java.lang.reflect.*;
import java.net.MalformedURLException;
import java.net.URI;
import java.net.URISyntaxException;
import java.net.URL;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.*;
import java.util.concurrent.ExecutorService;
import java.util.jar.*;
import java.util.stream.Collectors;

/**
 * Test tool only, never part of the mod. Runs Lua files in the game's own Lua interpreter, read from
 * projectzomboid.jar. No game is started.
 *
 * The Lua files get these functions:
 *   print(text)        writes a line
 *   require(name)      loads name.lua from the first of the folders that has it, once, and returns what it returns, like the game does
 *   load(path)         runs a Lua file, each time it is called
 *   loadGameScripts()  reads the game's own items and recipes, see below
 *   takeGameErrors()   returns the errors in the game's Java code since the last call, one below the other
 *   readFile(path)     returns the text of a file
 *   writeFile(path, text)       writes a file into the folder that stands in for the player's folder "Zomboid"
 *   loadServerMods(mods, side, setting)  loads the mods of a server that are in that folder, see below
 *   startActionStates(character, group)  gives a character the action states of a "player" or a "zombie", with the game's own rules, see below
 *   updateActionState(character)  lets the game choose the character's next action state, as it does in each frame
 *
 * usage: java LuaHost <projectzomboid.jar> <folder with Lua>[;<folder>...] <file.lua>...
 */
public class LuaHost {
    /** The game is built for a newer Java than most machines have. Its classes run on an older one too. */
    static class GameLoader extends ClassLoader {
        final File file;
        final JarFile jar;
        final int newest = Runtime.version().feature() + 44;

        GameLoader(File file) throws IOException {
            super(ClassLoader.getPlatformClassLoader());
            this.file = file;
            jar = new JarFile(file);
        }

        /** The game's jar also has programs for the screen in it, and some classes look for them there. */
        @Override
        protected URL findResource(String name) {
            try {
                return jar.getJarEntry(name) == null ? null : new URI("jar:" + file.toURI() + "!/" + name).toURL();
            } catch (URISyntaxException | MalformedURLException e) {
                return null;
            }
        }

        @Override
        protected Enumeration<URL> findResources(String name) {
            URL resource = findResource(name);
            return Collections.enumeration(resource == null ? List.of() : List.of(resource));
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
    static boolean hasGameCodeRun;
    /** Stands in for the player's folder "Zomboid". */
    static Path playerFolder;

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

    /** Calls a static function of the game, or one of the object that a class keeps in its field "instance". */
    static Object call(String className, String name, Object... values) throws Exception {
        Class<?>[] types = new Class<?>[values.length];
        for (int i = 0; i < types.length; i++) {
            types[i] = values[i] instanceof Boolean ? boolean.class : values[i] instanceof List ? List.class : values[i].getClass();
        }
        Method method = type(className).getMethod(name, types);
        Object target = Modifier.isStatic(method.getModifiers()) ? null : staticField(type(className), "instance");
        return method.invoke(target, values);
    }

    /** A Java function that Lua can call. When it returns an array, Lua gets several values. */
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
            Object[] results = result == null ? new Object[0] : result instanceof Object[] several ? several : new Object[]{result};
            for (Object each : results) push.invoke(args[0], each);
            return results.length;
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

    /**
     * Reads the game's own items and recipes. This takes a few seconds. It does it as a server, because a server needs no screen and no physics.
     * Afterwards, Lua also has the game's Java classes and functions. What the Lua files have defined themselves stays as it is.
     * Returns a table with all of the game's functions, also those that the Lua files have replaced.
     */
    static Object loadGameScripts() throws Exception {
        hasGameCodeRun = true;
        Class<?> luaManager = type("zombie.Lua.LuaManager"), server = type("zombie.network.GameServer");
        setField(server, null, "server", true);
        // Otherwise, the game empties the table with everything that the Lua files have so far, and stops them.
        setField(luaManager, null, "env", null);
        setField(luaManager, null, "thread", null);
        call("zombie.ZomboidFileSystem", "setCacheDir", Files.createTempDirectory("game").toString());
        call("zombie.ZomboidFileSystem", "init");
        call("zombie.Lua.LuaManager", "init");
        call("zombie.characters.skills.PerkFactory", "init");
        call("zombie.scripting.ScriptManager", "Load");
        call("zombie.ZomboidFileSystem", "loadFileGuidTable");
        // Without this, the game can't load a garment's look. It doesn't do that yet, see loadClothingItems().
        Object assetManagers = staticField(type("zombie.GameWindow"), "assetManagers");
        Object assetType = staticField(type("zombie.core.skinnedmodel.population.ClothingItem"), "ASSET_TYPE");
        Object clothingLoader = staticField(type("zombie.core.skinnedmodel.population.ClothingItemAssetManager"), "instance");
        clothingLoader.getClass().getMethod("create", assetType.getClass(), assetManagers.getClass()).invoke(clothingLoader, assetType, assetManagers);
        // What a character needs: a body, clothes and noises
        for (String name : List.of("ClothingDecals", "HairStyles", "BeardStyles", "VoiceStyles", "OutfitManager", "PopTemplateManager"))
            call("zombie.core.skinnedmodel.population." + name, "init");
        setField(type("zombie.SoundManager"), null, "instance", type("zombie.DummySoundManager").getConstructor().newInstance());
        setField(type("zombie.audio.BaseSoundBank"), null, "instance", type("zombie.audio.DummySoundBank").getConstructor().newInstance());
        // What a character holds registers itself there.
        setField(type("zombie.entity.GameEntityManager"), null, "engine", type("zombie.entity.Engine").getConstructor().newInstance());
        setField(server, null, "server", false);

        Object gameEnv = staticField(luaManager, "env");
        setField(luaManager, null, "env", env);
        setField(luaManager, null, "thread", thread);
        Method get = type("se.krka.kahlua.vm.KahluaTable").getMethod("rawget", Object.class);
        // This table has the functions of each Java class.
        copyMissing(get.invoke(gameEnv, "__classmetatables"), get.invoke(env, "__classmetatables"));
        copyMissing(gameEnv, env);
        return gameEnv;
    }

    /**
     * Gives a character the action states of a "player" or a "zombie", with the game's own rules in media/actiongroups, as IsoPlayer.checkActionGroup()
     * does. A ragdoll needs the game's physics, which don't run here. So the check says whether the character has a ragdoll, and whether it still moves:
     * character:setVariable("isRagdoll", true) and character:setVariable("isSimulationActive", true).
     */
    static Object startActionStates(Object character, String groupName) throws Exception {
        // One of the rules asks whether the character can become a ragdoll. The game needs an animation player to answer that, but it doesn't have to have a model.
        Constructor<?> newAnimationPlayer = type("zombie.core.skinnedmodel.animation.AnimationPlayer").getDeclaredConstructor();
        newAnimationPlayer.setAccessible(true);
        setField(type("zombie.characters.IsoGameCharacter"), character, "animPlayer", newAnimationPlayer.newInstance());
        Object states = character.getClass().getMethod("getActionContext").invoke(character);
        Object group = call("zombie.characters.action.ActionGroup", "getActionGroup", groupName);
        states.getClass().getMethod("setGroup", group.getClass()).invoke(states, group);
        String animations = "zombie.core.skinnedmodel.advancedanimation.";
        Class<?> variable = type(animations + "IAnimationVariableSlot"), description = type(animations + "IAnimationVariableSlotDescriptor");
        for (String name : List.of("isRagdoll", "isSimulationActive")) {
            Object answer = type(animations + "AnimationVariableSlotBool").getConstructor(String.class, description).newInstance(name, null);
            character.getClass().getMethod("setVariable", variable).invoke(character, answer);
        }
        return null;
    }

    /** Lets the game choose the character's next action state, as it does in each frame. */
    static Object updateActionState(Object character) throws Exception {
        Object states = character.getClass().getMethod("getActionContext").invoke(character);
        states.getClass().getMethod("update").invoke(states);
        return null;
    }

    /** Loads what the game's garments look like. The game does it in the background while it starts, and until then, a garment has no look at all. */
    static Object loadClothingItems() throws Exception {
        Object files = staticField(type("zombie.GameWindow"), "fileSystem");
        Method hasWork = files.getClass().getMethod("hasWork"), update = files.getClass().getMethod("updateAsyncTransactions");
        while ((Boolean) hasWork.invoke(files)) update.invoke(files);
        // Its threads would keep Java running after the check.
        Field threads = files.getClass().getDeclaredField("executor");
        threads.setAccessible(true);
        ((ExecutorService) threads.get(files)).shutdown();
        return null;
    }

    /** Saves an item of the game and loads it again, as a save does, or a server that sends it to a player. */
    static Object saveAndLoad(Object item) throws Exception {
        Class<?> itemType = type("zombie.inventory.InventoryItem");
        ByteBuffer bytes = ByteBuffer.allocate(1 << 16);
        itemType.getMethod("saveWithSize", ByteBuffer.class, boolean.class).invoke(item, bytes, false);
        bytes.flip();
        // A save names the kind of item by its number in the world's dictionary. There is no world here, so the game gets a new item to fill.
        Object copy = call("zombie.inventory.InventoryItemFactory", "CreateItem", itemType.getMethod("getFullType").invoke(item));
        Method load = itemType.getMethod("loadItem", ByteBuffer.class, int.class, boolean.class, itemType);
        return load.invoke(null, bytes, call("zombie.iso.IsoWorld", "getWorldVersion"), true, copy);
    }

    static Object writeFile(String path, String text) throws IOException {
        if (playerFolder == null) playerFolder = Files.createTempDirectory("player");
        Path file = playerFolder.resolve(path);
        Files.createDirectories(file.getParent());
        Files.writeString(file, text);
        return null;
    }

    /**
     * Loads the mods of a server in the same steps as the game: like the server when it starts (side "server"), or like the game of a player
     * who joins it (side "client"). It runs the file registries.lua of each mod, and no other Lua. The setting is what the server's option
     * "Mods" says at that moment.
     * Returns the order of the mods, the Lua checksum, and a table with everything that the files have defined.
     */
    @SuppressWarnings("unchecked")
    static Object[] loadServerMods(String mods, String side, String setting) throws Exception {
        Class<?> luaManager = type("zombie.Lua.LuaManager"), server = type("zombie.network.GameServer"), client = type("zombie.network.GameClient");
        boolean isServer = side.equals("server");
        hasGameCodeRun = true;
        setField(server, null, "server", isServer);
        setField(client, null, "client", !isServer);
        // Otherwise, the game empties the table with everything that the Lua files have so far, and stops them.
        setField(luaManager, null, "env", null);
        setField(luaManager, null, "thread", null);
        call("zombie.ZomboidFileSystem", "setCacheDir", playerFolder.toString());
        call("zombie.gameStates.ChooseGameInfo", "Reset");
        call("zombie.ZomboidFileSystem", "Reset");
        call("zombie.ZomboidFileSystem", "init");
        call("zombie.Lua.LuaManager", "init");
        List<String> serverMods = (List<String>) client.getField("serverMods").get(staticField(client, "instance"));
        serverMods.clear();
        serverMods.addAll(List.of(mods.split(";")));
        call("zombie.ZomboidFileSystem", "loadMods", isServer ? serverMods : "client");
        call("zombie.network.ServerOptions", "putOption", "Mods", setting);
        call("zombie.scripting.objects.ModRegistries", "init");

        call("zombie.network.NetChecksum$GroupOfFiles", "initChecksum");
        call("zombie.Lua.LuaManager", "initChecksum");
        for (String folder : List.of("shared", "client", "server")) call("zombie.Lua.LuaManager", "LoadDirBase", folder, true);
        call("zombie.Lua.LuaManager", "finishChecksum");
        Object gameEnv = staticField(luaManager, "env");
        setField(luaManager, null, "env", env);
        setField(luaManager, null, "thread", thread);
        String order = String.join(";", (List<String>) call("zombie.ZomboidFileSystem", "getModIDs"));
        return new Object[]{order, staticField(isServer ? server : client, "checksum"), gameEnv};
    }

    /** When the game's Java code fails, Lua gets no answer and goes on. The game keeps the errors in this list. */
    @SuppressWarnings("unchecked")
    static String takeGameErrors() throws Exception {
        List<String> errors = (List<String>) staticField(type("se.krka.kahlua.vm.KahluaThread"), "m_errors_list");
        String text = String.join("\n", errors);
        errors.clear();
        return text;
    }

    static void copyMissing(Object from, Object to) throws Exception {
        Class<?> table = type("se.krka.kahlua.vm.KahluaTable"), iteratorType = type("se.krka.kahlua.vm.KahluaTableIterator");
        Method get = table.getMethod("rawget", Object.class), set = table.getMethod("rawset", Object.class, Object.class);
        Method advance = iteratorType.getMethod("advance"), key = iteratorType.getMethod("getKey"), value = iteratorType.getMethod("getValue");
        Object iterator = table.getMethod("iterator").invoke(from);
        while ((Boolean) advance.invoke(iterator)) {
            if (get.invoke(to, key.invoke(iterator)) == null) set.invoke(to, key.invoke(iterator), value.invoke(iterator));
        }
    }

    public static void main(String[] args) throws Exception {
        // The game writes its own log there. The results of the checks go to "out".
        System.setOut(System.err);
        game = new GameLoader(new File(args[0]));
        Thread.currentThread().setContextClassLoader(game);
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
        define("loadGameScripts", a -> loadGameScripts());
        define("takeGameErrors", a -> takeGameErrors());
        define("startActionStates", a -> startActionStates(a.get(0), (String) a.get(1)));
        define("updateActionState", a -> updateActionState(a.get(0)));
        define("loadClothingItems", a -> loadClothingItems());
        define("saveAndLoad", a -> saveAndLoad(a.get(0)));
        // The game's Java code looks for the player of this computer in a list of its own.
        define("setFirstPlayer", a -> { ((Object[]) staticField(type("zombie.characters.IsoPlayer"), "players"))[0] = a.get(0); return null; });
        define("readFile", a -> Files.readString(Paths.get((String) a.get(0))));
        define("writeFile", a -> writeFile((String) a.get(0), (String) a.get(1)));
        define("loadServerMods", a -> loadServerMods((String) a.get(0), (String) a.get(1), (String) a.get(2)));
        for (int i = 2; i < args.length; i++) run(Paths.get(args[i]));
        String errors = takeGameErrors();
        // An error that a check has caught in Lua is in this list, too. So the list only counts when the game's Java code has run.
        if (hasGameCodeRun && !errors.isEmpty()) out.println("FAIL the game's Java code runs without an error   " + errors.lines().limit(12).collect(Collectors.joining(" | ")));
    }
}
