<script setup lang="ts">
defineProps<{
  mensagemRespondida: { conteudo: string; remetente_tipo: string } | null;
  cancelavel?: boolean;
}>();

defineEmits<{ cancelar: [] }>();
</script>

<template>
  <div
    v-if="mensagemRespondida"
    class="flex items-start justify-between gap-2 border-l-2 border-primary-500 bg-dn-surface rounded px-2 py-1 mb-1"
  >
    <div class="min-w-0">
      <p class="text-xs font-medium text-primary-600">
        {{ mensagemRespondida.remetente_tipo === 'cliente' ? 'Cliente' : 'Você' }}
      </p>
      <p class="text-xs text-gray-500 truncate">{{ mensagemRespondida.conteudo }}</p>
    </div>
    <button v-if="cancelavel" type="button" class="text-gray-400 hover:text-gray-600 flex-shrink-0" @click="$emit('cancelar')">
      ✕
    </button>
  </div>
</template>
