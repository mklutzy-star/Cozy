package dev.cozywitch;

import net.minecraft.network.RegistryFriendlyByteBuf;
import net.minecraft.network.codec.ByteBufCodecs;
import net.minecraft.network.codec.StreamCodec;
import net.minecraft.network.protocol.common.custom.CustomPacketPayload;

/** Sent by the spell list menu when the player picks a spell. */
public record SelectSpellPayload(int spell) implements CustomPacketPayload {
	public static final CustomPacketPayload.Type<SelectSpellPayload> TYPE = new CustomPacketPayload.Type<>(CozyWitch.id("select_spell"));
	public static final StreamCodec<RegistryFriendlyByteBuf, SelectSpellPayload> CODEC = StreamCodec.composite(
			ByteBufCodecs.VAR_INT, SelectSpellPayload::spell,
			SelectSpellPayload::new);

	@Override
	public Type<? extends CustomPacketPayload> type() {
		return TYPE;
	}
}
