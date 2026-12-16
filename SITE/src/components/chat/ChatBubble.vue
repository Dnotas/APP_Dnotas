<script setup lang="ts">
import ReplyPreview from './ReplyPreview.vue';
import AudioPlayer from './AudioPlayer.vue';

interface Mensagem {
  id: string;
  conteudo: string;
  remetente_tipo: string;
  remetente_nome?: string;
  tipo_conteudo?: string;
  arquivo_nome?: string | null;
  arquivo_url?: string | null;
  responde_mensagem_id?: string | null;
  created_at?: string;
}

const props = defineProps<{
  mensagem: Mensagem;
  mensagemRespondida: { conteudo: string; remetente_tipo: string } | null;
}>();

defineEmits<{ responder: [] }>();

function urlAbsolutaDoAnexo(url: string): string {
  if (url.startsWith('http')) return url;
  return `${import.meta.env.VITE_API_URL}${url}`;
}

function formatarHora(iso?: string): string {
  if (!iso) return '';
  return new Date(iso).toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' });
}
</script>

<template>
  <div
    class="flex group"
    :class="props.mensagem.remetente_tipo === 'cliente' ? 'justify-start' : 'justify-end'"
  >
    <button
      v-if="props.mensagem.remetente_tipo !== 'sistema'"
      type="button"
      class="self-center mx-1 text-xs text-gray-400 opacity-0 group-hover:opacity-100 transition-opacity"
      title="Responder"
      @click="$emit('responder')"
    >
      ↩
    </button>
    <div
      class="max-w-xs lg:max-w-md px-4 py-2 rounded-lg"
      :class="props.mensagem.remetente_tipo === 'cliente'
        ? 'bg-dn-surface text-gray-900 shadow-sm'
        : props.mensagem.remetente_tipo === 'funcionario'
          ? 'bg-primary-600 text-white'
          : 'bg-gray-200 text-gray-700'"
    >
      <p v-if="props.mensagem.remetente_tipo === 'sistema'" class="text-xs font-medium text-gray-600 mb-1">
        {{ props.mensagem.remetente_nome }}
      </p>

      <ReplyPreview :mensagem-respondida="mensagemRespondida" />

      <AudioPlayer
        v-if="props.mensagem.tipo_conteudo === 'audio' && props.mensagem.arquivo_url"
        :url="urlAbsolutaDoAnexo(props.mensagem.arquivo_url)"
      />
      <p v-else class="text-sm whitespace-pre-wrap">{{ props.mensagem.conteudo }}</p>

      <div
        v-if="props.mensagem.arquivo_url && props.mensagem.tipo_conteudo !== 'audio'"
        class="mt-2 p-2 bg-gray-100 rounded border"
        :class="props.mensagem.remetente_tipo !== 'cliente' ? 'bg-primary-500' : ''"
      >
        <a
          :href="urlAbsolutaDoAnexo(props.mensagem.arquivo_url)"
          target="_blank"
          class="text-xs flex items-center space-x-1 hover:underline"
          :class="props.mensagem.remetente_tipo !== 'cliente' ? 'text-white' : 'text-gray-700'"
        >
          <span>📎 {{ props.mensagem.arquivo_nome }}</span>
        </a>
      </div>

      <p
        v-if="props.mensagem.created_at"
        class="text-xs mt-1"
        :class="props.mensagem.remetente_tipo === 'cliente' ? 'text-gray-500' :
                props.mensagem.remetente_tipo === 'funcionario' ? 'text-primary-100' : 'text-gray-500'"
      >
        {{ formatarHora(props.mensagem.created_at) }}
      </p>
    </div>
  </div>
</template>
