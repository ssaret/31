package com.silentaura.client.mixin;

import com.silentaura.client.RotationManager;
import com.silentaura.client.SALog;
import net.minecraft.client.Minecraft;
import net.minecraft.client.multiplayer.ClientPacketListener;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(ClientPacketListener.class)
public abstract class ClientPacketListenerMixin {

    // require = 0: если сигнатура метода в этой сборке отличается, миксин тихо пропускается, а не роняет запуск
    @Inject(method = "handleMovePlayer", at = @At("HEAD"), require = 0)
    private void silentaura$logServerTeleport(CallbackInfo ci) {
        Minecraft client = Minecraft.getInstance();
        if (client.player == null) {
            return;
        }
        SALog.event("SETBACK", "server position packet: pos=(%.3f, %.3f, %.3f) cam=(%.3f, %.3f) enabled=%b hasRot=%b",
                client.player.getX(), client.player.getY(), client.player.getZ(),
                client.player.getYRot(), client.player.getXRot(),
                RotationManager.enabled, RotationManager.hasRotation());
    }
}
