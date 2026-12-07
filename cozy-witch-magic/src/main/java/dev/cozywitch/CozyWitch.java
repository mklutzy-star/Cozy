package dev.cozywitch;

import com.mojang.serialization.Codec;

import net.fabricmc.api.ModInitializer;
import net.fabricmc.fabric.api.creativetab.v1.CreativeModeTabEvents;
import net.fabricmc.fabric.api.event.lifecycle.v1.ServerEntityEvents;
import net.fabricmc.fabric.api.event.lifecycle.v1.ServerLifecycleEvents;
import net.fabricmc.fabric.api.event.lifecycle.v1.ServerTickEvents;
import net.fabricmc.fabric.api.event.player.AttackEntityCallback;
import net.fabricmc.fabric.api.networking.v1.PayloadTypeRegistry;
import net.fabricmc.fabric.api.networking.v1.ServerPlayConnectionEvents;
import net.fabricmc.fabric.api.networking.v1.ServerPlayNetworking;

import net.minecraft.core.Registry;
import net.minecraft.core.component.DataComponentType;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.core.registries.Registries;
import net.minecraft.network.codec.ByteBufCodecs;
import net.minecraft.resources.Identifier;
import net.minecraft.resources.ResourceKey;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.item.CreativeModeTabs;
import net.minecraft.world.item.Item;
import net.minecraft.world.item.Rarity;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import dev.cozywitch.spell.Auras;
import dev.cozywitch.spell.GraspingHand;
import dev.cozywitch.spell.SpellEffects;

public class CozyWitch implements ModInitializer {
	public static final String MOD_ID = "cozywitch";
	public static final Logger LOGGER = LoggerFactory.getLogger(MOD_ID);

	/** Which spell the book currently has open (index into {@link dev.cozywitch.spell.Spell#values()}). */
	public static final DataComponentType<Integer> SELECTED_SPELL = Registry.register(
			BuiltInRegistries.DATA_COMPONENT_TYPE,
			id("selected_spell"),
			DataComponentType.<Integer>builder().persistent(Codec.INT).networkSynchronized(ByteBufCodecs.VAR_INT).build());

	public static final ResourceKey<Item> SPELLBOOK_KEY = ResourceKey.create(Registries.ITEM, id("spellbook"));

	public static final Item SPELLBOOK = Registry.register(
			BuiltInRegistries.ITEM,
			SPELLBOOK_KEY,
			new SpellbookItem(new Item.Properties()
					.setId(SPELLBOOK_KEY)
					.stacksTo(1)
					.rarity(Rarity.UNCOMMON)
					.component(SELECTED_SPELL, 0)));

	@Override
	public void onInitialize() {
		CreativeModeTabEvents.modifyOutputEvent(CreativeModeTabs.TOOLS_AND_UTILITIES).register(content -> content.accept(SPELLBOOK));
		ServerTickEvents.END_SERVER_TICK.register(server -> {
			SpellEffects.tick();
			Auras.tick(server);
		});

		// Spell list menu -> server.
		PayloadTypeRegistry.serverboundPlay().register(SelectSpellPayload.TYPE, SelectSpellPayload.CODEC);
		ServerPlayNetworking.registerGlobalReceiver(SelectSpellPayload.TYPE, (payload, context) ->
				context.server().execute(() -> SpellbookItem.select(context.player(), payload.spell())));

		// Attack flourish while holding the book.
		AttackEntityCallback.EVENT.register((player, level, hand, entity, hitResult) -> {
			if (level instanceof ServerLevel serverLevel && player instanceof ServerPlayer serverPlayer && SpellbookItem.isHolding(player)) {
				Auras.attack(serverLevel, serverPlayer, entity);
			}
			return InteractionResult.PASS;
		});

		// Grasping Hands never outlive their witch or the world session.
		ServerPlayConnectionEvents.DISCONNECT.register((handler, server) -> {
			GraspingHand.releaseFor(handler.player);
			Auras.forget(handler.player);
		});
		ServerLifecycleEvents.SERVER_STOPPING.register(server -> GraspingHand.releaseAll());
		ServerEntityEvents.ALLOW_LOAD.register((entity, level, spawnReason, isLoadedFromDisk) -> !(isLoadedFromDisk && GraspingHand.isHandPart(entity)));
		LOGGER.info("The cozy witch's spellbook is ready.");
	}

	public static Identifier id(String path) {
		return Identifier.fromNamespaceAndPath(MOD_ID, path);
	}
}
