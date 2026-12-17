<script setup lang="ts">
import { computed } from 'vue';
import { formatDistanceToNow } from 'date-fns';
import { ptBR } from 'date-fns/locale';

interface Conversa {
  id: string;
  cliente_nome?: string;
  titulo?: string;
  status: string;
  prioridade?: string;
  atendente_nome?: string | null;
  mensagens_nao_lidas?: number;
  ultima_mensagem_em?: string;
  ultima_mensagem?: string;
}

const props = defineProps<{
  conversa: Conversa;
  selecionada?: boolean;
}>();

defineEmits<{ selecionar: []; assumir: []; finalizar: [] }>();

const nomeCliente = computed(() => props.conversa.cliente_nome || props.conversa.titulo || '?');
const prioridade = computed(() => props.conversa.prioridade || 'normal');

function formatarTempo(dateString?: string): string {
  if (!dateString) return '';
  return formatDistanceToNow(new Date(dateString), { addSuffix: true, locale: ptBR });
}

const statusDot: Record<string, string> = {
  aberto: 'bg-green-400',
  em_atendimento: 'bg-primary-500',
  aguardando_cliente: 'bg-yellow-400',
  finalizado: 'bg-gray-400',
};

const statusBadge: Record<string, string> = {
  aberto: 'bg-green-100 text-green-800',
  em_atendimento: 'bg-dn-surface text-primary-600',
  aguardando_cliente: 'bg-yellow-100 text-yellow-800',
  finalizado: 'bg-gray-100 text-gray-800',
};

const statusText: Record<string, string> = {
  aberto: 'Aberto',
  em_atendimento: 'Em atendimento',
  aguardando_cliente: 'Aguardando',
  finalizado: 'Finalizado',
};

const prioridadeBadge: Record<string, string> = {
  baixa: 'bg-gray-100 text-gray-800',
  normal: 'bg-dn-surface text-primary-600',
  alta: 'bg-orange-100 text-orange-800',
  urgente: 'bg-red-100 text-red-800',
};
</script>

<template>
  <div
    class="px-4 py-4 hover:bg-dn-bg cursor-pointer transition-colors relative border-b border-dn-border"
    :class="{ 'bg-dn-bg border-r-2 border-r-primary-500': selecionada }"
    @click="$emit('selecionar')"
  >
    <div
      v-if="prioridade === 'alta' || prioridade === 'urgente'"
      class="absolute left-0 top-0 bottom-0 w-1"
      :class="prioridade === 'urgente' ? 'bg-red-500' : 'bg-orange-400'"
    ></div>

    <div class="flex items-start space-x-3">
      <div class="flex-shrink-0 relative">
        <div class="h-10 w-10 rounded-full bg-primary-600 flex items-center justify-center">
          <span class="text-white text-sm font-medium">
            {{ nomeCliente.charAt(0).toUpperCase() }}
          </span>
        </div>
        <div
          class="absolute -bottom-1 -right-1 h-3 w-3 border-2 border-dn-surface rounded-full"
          :class="statusDot[props.conversa.status] || 'bg-gray-400'"
        ></div>
      </div>

      <div class="flex-1 min-w-0">
        <div class="flex items-center justify-between">
          <p class="text-sm font-medium text-gray-900 truncate">
            {{ nomeCliente }}
          </p>
          <div class="flex items-center space-x-1">
            <span
              v-if="(props.conversa.mensagens_nao_lidas || 0) > 0"
              class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800"
            >
              {{ props.conversa.mensagens_nao_lidas }}
            </span>
            <span class="text-xs text-gray-500">
              {{ formatarTempo(props.conversa.ultima_mensagem_em) }}
            </span>
          </div>
        </div>

        <p v-if="props.conversa.titulo" class="text-sm font-medium text-gray-600 truncate mt-1">
          {{ props.conversa.titulo }}
        </p>

        <div class="flex items-center justify-between mt-1">
          <span
            class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium"
            :class="statusBadge[props.conversa.status] || 'bg-gray-100 text-gray-800'"
          >
            {{ statusText[props.conversa.status] || props.conversa.status }}
          </span>

          <div v-if="props.conversa.status === 'aberto'" class="flex items-center gap-3">
            <button
              type="button"
              class="text-xs font-medium text-primary-600 hover:underline"
              @click.stop="$emit('assumir')"
            >
              Assumir
            </button>
            <button
              type="button"
              class="text-xs font-medium text-gray-500 hover:underline"
              @click.stop="$emit('finalizar')"
            >
              Finalizar
            </button>
          </div>

          <span
            v-else-if="prioridade !== 'normal'"
            class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium"
            :class="prioridadeBadge[prioridade] || 'bg-gray-100 text-gray-800'"
          >
            {{ prioridade.charAt(0).toUpperCase() + prioridade.slice(1) }}
          </span>
        </div>

        <p class="text-xs text-gray-500 truncate mt-1">
          {{ props.conversa.ultima_mensagem || 'Nenhuma mensagem ainda' }}
        </p>
      </div>
    </div>
  </div>
</template>
