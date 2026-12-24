package com.silentaura.client;

import net.fabricmc.loader.api.FabricLoader;
import net.minecraft.client.Minecraft;

import java.io.BufferedWriter;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.stream.Stream;

/**
 * Файловый лог для разбора флагов античита. Папка: &lt;папка игры&gt;/silentaura-logs/.
 * Запись идёт в отдельном потоке, чтобы не ронять FPS и тики.
 */
public final class SALog {
    private static final long MAX_BYTES = 24L * 1024 * 1024;
    private static final int KEEP_FILES = 10;
    private static final BlockingQueue<String> QUEUE = new LinkedBlockingQueue<>(20000);

    private static volatile boolean ready = false;
    private static Path file;
    private static long written = 0;
    private static long tick = 0;

    private SALog() {
    }

    public static void init() {
        try {
            Path dir = FabricLoader.getInstance().getGameDir().resolve("silentaura-logs");
            Files.createDirectories(dir);
            pruneOld(dir);

            String stamp = LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyy-MM-dd_HH-mm-ss"));
            file = dir.resolve("silentaura-" + stamp + ".log");

            Thread writer = new Thread(SALog::drain, "SilentAura-Log");
            writer.setDaemon(true);
            writer.start();
            Runtime.getRuntime().addShutdownHook(new Thread(SALog::flushRemaining, "SilentAura-Log-Flush"));
            ready = true;

            String version = FabricLoader.getInstance().getModContainer("silent-aura")
                    .map(c -> c.getMetadata().getVersion().getFriendlyString()).orElse("?");
            event("INIT", "mod=" + version
                    + " mc=" + FabricLoader.getInstance().getModContainer("minecraft")
                    .map(c -> c.getMetadata().getVersion().getFriendlyString()).orElse("?")
                    + " loader=" + FabricLoader.getInstance().getModContainer("fabricloader")
                    .map(c -> c.getMetadata().getVersion().getFriendlyString()).orElse("?")
                    + " java=" + System.getProperty("java.version")
                    + " os=" + System.getProperty("os.name"));
        } catch (IOException | RuntimeException e) {
            ready = false;
        }
    }

    public static void nextTick() {
        tick++;
    }

    public static void event(String tag, String message) {
        if (!ready) {
            return;
        }
        String line = LocalDateTime.now().format(DateTimeFormatter.ofPattern("HH:mm:ss.SSS"))
                + " t=" + tick + " [" + tag + "] " + message + System.lineSeparator();
        QUEUE.offer(line);
    }

    public static void event(String tag, String format, Object... args) {
        if (!ready) {
            return;
        }
        event(tag, String.format(Locale.ROOT, format, args));
    }

    public static void sessionInfo(Minecraft client, String reason) {
        if (!ready) {
            return;
        }
        String server = client.getCurrentServer() != null ? client.getCurrentServer().ip : "singleplayer/unknown";
        double sens = client.options != null ? client.options.sensitivity().get() : -1;
        event("SESSION", "%s server=%s sens=%.4f gcd=%.7f ping=%dms jitter=%.1f",
                reason, server, sens, RotationManager.getMouseGcd(client),
                PingTracker.getRawPingMs(), PingTracker.getJitterMs());
    }

    private static void drain() {
        try (BufferedWriter out = Files.newBufferedWriter(file, StandardCharsets.UTF_8)) {
            while (true) {
                String line = QUEUE.take();
                if (written < MAX_BYTES) {
                    out.write(line);
                    written += line.length();
                    if (QUEUE.isEmpty()) {
                        out.flush();
                    }
                }
            }
        } catch (InterruptedException | IOException ignored) {
            // поток логирования завершается вместе с игрой
        }
    }

    private static void flushRemaining() {
        if (!ready || file == null) {
            return;
        }
        try (BufferedWriter out = Files.newBufferedWriter(file, StandardCharsets.UTF_8,
                java.nio.file.StandardOpenOption.APPEND)) {
            String line;
            while ((line = QUEUE.poll()) != null && written < MAX_BYTES) {
                out.write(line);
                written += line.length();
            }
        } catch (IOException ignored) {
            // при закрытии игры потерять хвост лога допустимо
        }
    }

    private static void pruneOld(Path dir) throws IOException {
        try (Stream<Path> files = Files.list(dir)) {
            Path[] logs = files.filter(p -> p.getFileName().toString().startsWith("silentaura-"))
                    .sorted().toArray(Path[]::new);
            for (int i = 0; i < logs.length - (KEEP_FILES - 1); i++) {
                Files.deleteIfExists(logs[i]);
            }
        }
    }
}
