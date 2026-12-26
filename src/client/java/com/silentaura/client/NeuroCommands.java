package com.silentaura.client;

import com.mojang.brigadier.arguments.StringArgumentType;
import net.fabricmc.fabric.api.client.command.v2.ClientCommandManager;
import net.fabricmc.fabric.api.client.command.v2.ClientCommandRegistrationCallback;
import net.minecraft.client.Minecraft;
import net.minecraft.network.chat.Component;

/** Клиентские команды: /train neu name, /train stop, /load name, /del name. */
public final class NeuroCommands {
    private NeuroCommands() {}

    private static void say(String text) {
        Minecraft mc = Minecraft.getInstance();
        if (mc.player != null) {
            mc.player.displayClientMessage(Component.literal(text), false);
        }
    }

    public static void register() {
        ClientCommandRegistrationCallback.EVENT.register((dispatcher, registryAccess) -> {
            dispatcher.register(ClientCommandManager.literal("train")
                    .then(ClientCommandManager.literal("neu")
                            .then(ClientCommandManager.argument("name", StringArgumentType.word())
                                    .executes(ctx -> {
                                        String err = NeuroRotation.startRecording(StringArgumentType.getString(ctx, "name"));
                                        say(err != null ? "§c" + err
                                                : "§aЗапись пошла. Дерись с игроками как обычно, затем /train stop");
                                        return 1;
                                    })))
                    .then(ClientCommandManager.literal("neu2")
                            .then(ClientCommandManager.argument("name", StringArgumentType.word())
                                    .executes(ctx -> {
                                        String err = NeuroRotation.startRecording(StringArgumentType.getString(ctx, "name"), true);
                                        say(err != null ? "§c" + err
                                                : "§aЗапись для GRU. Лучше 20+ минут дуэлей, затем /train stop");
                                        return 1;
                                    })))
                    .then(ClientCommandManager.literal("neu3")
                            .then(ClientCommandManager.argument("name", StringArgumentType.word())
                                    .executes(ctx -> {
                                        String err = NeuroRotation.startRecording(StringArgumentType.getString(ctx, "name"), 2);
                                        say(err != null ? "§c" + err
                                                : "§aЗапись паттернов прицела. Целься сам, затем /train stop");
                                        return 1;
                                    })))
                    .then(ClientCommandManager.literal("stop")
                            .executes(ctx -> {
                                String err = NeuroRotation.stopAndTrain(Minecraft.getInstance());
                                if (err != null && err.startsWith("OK:")) {
                                    say("§a" + err.substring(3));
                                } else {
                                    say(err != null ? "§c" + err : "§eОбучение запущено в фоне...");
                                }
                                return 1;
                            })));

            dispatcher.register(ClientCommandManager.literal("load")
                    .then(ClientCommandManager.argument("name", StringArgumentType.word())
                            .executes(ctx -> {
                                String n = StringArgumentType.getString(ctx, "name");
                                boolean ok = NeuroRotation.load(n);
                                say(ok ? "§aЗагружена модель " + n : "§cМодель не найдена: " + n);
                                return 1;
                            })));

            dispatcher.register(ClientCommandManager.literal("del")
                    .then(ClientCommandManager.argument("name", StringArgumentType.word())
                            .executes(ctx -> {
                                String n = StringArgumentType.getString(ctx, "name");
                                boolean ok = NeuroRotation.delete(n);
                                say(ok ? "§aУдалена модель " + n : "§cМодель не найдена: " + n);
                                return 1;
                            })));
        });
    }
}
