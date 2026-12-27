package com.silentaura.client;

import java.io.IOException;
import java.io.Reader;
import java.io.Writer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Properties;

/** Сохранение настроек и активной нейро-модели в silentaura-logs/neuro/settings.properties (не чистится ротацией логов). */
public final class Settings {
    private Settings() {}

    private static Path file() {
        return NeuroRotation.dir().resolve("settings.properties");
    }

    public static synchronized void save() {
        Properties p = new Properties();
        p.setProperty("neuralMode", Boolean.toString(RotationManager.neuralMode));
        String key = NeuroRotation.activeKey();
        p.setProperty("model", key == null ? "" : key);
        p.setProperty("headCone", Float.toString(RotationManager.maxHeadOffsetDeg));
        p.setProperty("zoneCycling", Boolean.toString(RotationManager.zoneCycling));
        p.setProperty("renderMode", Integer.toString(RotationManager.renderMode));
        p.setProperty("fakeDeviation", Boolean.toString(RotationManager.fakeDeviation));
        p.setProperty("sprintResetTicks", Integer.toString(SilentAuraClient.sprintResetTicks));
        try (Writer w = Files.newBufferedWriter(file(), StandardCharsets.UTF_8)) {
            p.store(w, "Silent Aura settings");
        } catch (IOException e) {
            SALog.event("SETTINGS", "save failed: %s", e);
        }
    }

    public static synchronized void load() {
        Path f = file();
        if (!Files.exists(f)) {
            return;
        }
        Properties p = new Properties();
        try (Reader r = Files.newBufferedReader(f, StandardCharsets.UTF_8)) {
            p.load(r);
        } catch (IOException e) {
            return;
        }
        try {
            RotationManager.maxHeadOffsetDeg = Float.parseFloat(p.getProperty("headCone", "180"));
            RotationManager.zoneCycling = Boolean.parseBoolean(p.getProperty("zoneCycling", "true"));
            RotationManager.renderMode = Integer.parseInt(p.getProperty("renderMode", "2"));
            RotationManager.fakeDeviation = Boolean.parseBoolean(p.getProperty("fakeDeviation", "false"));
            SilentAuraClient.sprintResetTicks = Integer.parseInt(p.getProperty("sprintResetTicks", "1"));
        } catch (NumberFormatException ignored) {
        }
        String model = p.getProperty("model", "");
        boolean loaded = !model.isEmpty() && NeuroRotation.loadRaw(model);
        RotationManager.neuralMode = loaded && Boolean.parseBoolean(p.getProperty("neuralMode", "false"));
        SALog.event("SETTINGS", "loaded model=%s loaded=%s neural=%s", model, loaded, RotationManager.neuralMode);
    }
}
