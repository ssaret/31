package com.silentaura.client;

import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.components.EditBox;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.network.chat.Component;

import java.util.List;

/** Экран выбора ротации и управления нейро-моделями. Открывается клавишей Right Shift. */
public class SilentAuraScreen extends Screen {
    private EditBox nameBox;

    private String notice = "";

    @Override
    public void onClose() {
        Settings.save();
        super.onClose();
    }

    public SilentAuraScreen() {
        super(Component.literal("Silent Aura"));
    }

    @Override
    protected void init() {
        int cx = this.width / 2;
        int y = 36;

        addRenderableWidget(Button.builder(Component.literal(
                        (!RotationManager.neuralMode ? "[Классика] " : "Классика"))
                , b -> {
                    RotationManager.neuralMode = false;
                    Settings.save();
                    rebuildWidgets();
                }).bounds(cx - 154, y, 150, 20).build());
        addRenderableWidget(Button.builder(Component.literal(
                        (RotationManager.neuralMode ? "[Нейро] " : "Нейро"))
                , b -> {
                    if (NeuroRotation.hasModel()) {
                        RotationManager.neuralMode = true;
                        Settings.save();
                    } else {
                        notice = "Нет модели: сначала запись (/train neu имя) или выбери модель из списка";
                    }
                    rebuildWidgets();
                }).bounds(cx + 4, y, 150, 20).build());

        y += 40;
        nameBox = new EditBox(this.font, cx - 154, y, 150, 20, Component.literal("имя"));
        nameBox.setMaxLength(24);
        nameBox.setValue("my");
        addRenderableWidget(nameBox);
        addRenderableWidget(Button.builder(Component.literal(
                        NeuroRotation.isRecording() ? "Стоп и обучить" : "Запись"),
                b -> {
                    if (NeuroRotation.isRecording()) {
                        String r = NeuroRotation.stopAndTrain(this.minecraft);
                        notice = r == null ? "Обучение запущено в фоне..." : r.startsWith("OK:") ? r.substring(3) : r;
                    } else {
                        String name = nameBox.getValue().isBlank() ? "my" : nameBox.getValue().trim();
                        String r = NeuroRotation.startRecording(name, true);
                        notice = r == null ? "Запись пошла: дерись, затем «Стоп и обучить»" : r;
                    }
                    rebuildWidgets();
                }).bounds(cx + 4, y, 150, 20).build());

        y += 30;
        List<String> models = NeuroRotation.listModels();
        int shown = Math.min(models.size(), 6);
        for (int i = 0; i < shown; i++) {
            final String n = models.get(i);
            boolean act = n.equals(NeuroRotation.activeKey());
            addRenderableWidget(Button.builder(Component.literal((act ? "* " : "") + n),
                    b -> {
                        NeuroRotation.load(n);
                        rebuildWidgets();
                    }).bounds(cx - 154, y, 220, 20).build());
            addRenderableWidget(Button.builder(Component.literal("Удалить"),
                    b -> {
                        NeuroRotation.delete(n);
                        if (!NeuroRotation.hasModel()) {
                            RotationManager.neuralMode = false;
                        }
                        Settings.save();
                        rebuildWidgets();
                    }).bounds(cx + 70, y, 84, 20).build());
            y += 24;
        }

        y += 6;
        float[] cones = {45.0f, 90.0f, 180.0f};
        addRenderableWidget(Button.builder(Component.literal(
                        RotationManager.maxHeadOffsetDeg >= 180.0f ? "Голова: 360°"
                                : "Голова: ±" + (int) RotationManager.maxHeadOffsetDeg + "°"),
                b -> {
                    float cur = RotationManager.maxHeadOffsetDeg;
                    float next = cones[0];
                    for (int i = 0; i < cones.length; i++) {
                        if (Math.abs(cones[i] - cur) < 0.5f) {
                            next = cones[(i + 1) % cones.length];
                        }
                    }
                    RotationManager.maxHeadOffsetDeg = next;
                    rebuildWidgets();
                }).bounds(cx - 154, y, 150, 20).build());
        addRenderableWidget(Button.builder(Component.literal(
                        "Сброс спринта: " + SilentAuraClient.sprintResetTicks + " тик"
                                + (SilentAuraClient.sprintResetLegit ? " (W-tap)" : "")),
                b -> {
                    int t = SilentAuraClient.sprintResetTicks;
                    if (t >= 3) {
                        SilentAuraClient.sprintResetTicks = 0;
                    } else {
                        SilentAuraClient.sprintResetTicks = t + 1;
                    }
                    rebuildWidgets();
                }).bounds(cx + 4, y, 150, 20).build());

        y += 24;
        addRenderableWidget(Button.builder(Component.literal(
                        "Зоны прицела: " + (RotationManager.zoneCycling ? "голова/плечо/торс" : "выкл")),
                b -> {
                    RotationManager.zoneCycling = !RotationManager.zoneCycling;
                    rebuildWidgets();
                }).bounds(cx - 154, y, 308, 20).build());

        y += 24;
        addRenderableWidget(Button.builder(Component.literal(
                        "Отвод (анти-бан): " + (RotationManager.fakeDeviation ? "вкл" : "выкл")),
                b -> {
                    RotationManager.fakeDeviation = !RotationManager.fakeDeviation;
                    rebuildWidgets();
                }).bounds(cx - 154, y, 308, 20).build());

        y += 24;
        String[] rm = {"silent (ничего не видно)", "голова на цель", "тело и голова на цель"};
        addRenderableWidget(Button.builder(Component.literal("Вид модели: " + rm[RotationManager.renderMode % 3]),
                b -> {
                    RotationManager.renderMode = (RotationManager.renderMode + 1) % 3;
                    rebuildWidgets();
                }).bounds(cx - 154, y, 308, 20).build());

        addRenderableWidget(Button.builder(Component.literal("Закрыть"), b -> onClose())
                .bounds(cx - 50, this.height - 30, 100, 20).build());
    }

    @Override
    public void render(GuiGraphics g, int mouseX, int mouseY, float partial) {
        super.render(g, mouseX, mouseY, partial);
        g.drawCenteredString(this.font, this.title, this.width / 2, 14, 0xFFFFFFFF);
        String status = RotationManager.neuralMode
                ? "Режим: нейро (" + NeuroRotation.activeName() + ")"
                : "Режим: классика";
        g.drawCenteredString(this.font, Component.literal(status), this.width / 2, 24, 0xFFAAAAAA);
        String rec = NeuroRotation.isRecording()
                ? "Идёт запись: " + NeuroRotation.recordedSamples() + " сэмплов"
                : (NeuroRotation.isTraining() ? "Идёт обучение..." : "Модели лежат в silentaura-logs/neuro");
        g.drawCenteredString(this.font, Component.literal(rec), this.width / 2, 96, 0xFF88CC88);
        if (!notice.isEmpty()) {
            g.drawCenteredString(this.font, Component.literal(notice), this.width / 2, this.height - 46, 0xFFFFCC66);
        }
    }

    @Override
    public boolean isPauseScreen() {
        return false;
    }
}
