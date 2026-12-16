<script setup lang="ts">
import { ref, computed } from 'vue';
import ReplyPreview from './ReplyPreview.vue';
import { useAudioRecorder } from '@/composables/useAudioRecorder';

interface MensagemRespondida {
  id: string;
  conteudo: string;
  remetente_tipo: string;
}

const props = defineProps<{
  mensagemRespondida: MensagemRespondida | null;
  enviando?: boolean;
}>();

const emit = defineEmits<{
  enviar: [payload: { conteudo: string; arquivo?: File | Blob; tipoConteudo: string; respondeMensagemId?: string }];
  cancelarResposta: [];
}>();

const texto = ref('');
const arquivoSelecionado = ref<File | null>(null);
const fileInput = ref<HTMLInputElement | null>(null);
const cameraInput = ref<HTMLInputElement | null>(null);

const { gravando, iniciar: iniciarGravacao, parar: pararGravacao } = useAudioRecorder();

const podeEnviarTexto = computed(() => texto.value.trim().length > 0 || arquivoSelecionado.value !== null);

function selecionarArquivo(event: Event) {
  const target = event.target as HTMLInputElement;
  if (target.files && target.files[0]) {
    arquivoSelecionado.value = target.files[0];
  }
}

function removerArquivo() {
  arquivoSelecionado.value = null;
  if (fileInput.value) fileInput.value.value = '';
  if (cameraInput.value) cameraInput.value.value = '';
}

function enviarTexto() {
  if (!podeEnviarTexto.value || props.enviando) return;
  const conteudo = texto.value.trim() || arquivoSelecionado.value!.name;
  emit('enviar', {
    conteudo,
    arquivo: arquivoSelecionado.value ?? undefined,
    tipoConteudo: arquivoSelecionado.value ? 'arquivo' : 'texto',
    respondeMensagemId: props.mensagemRespondida?.id,
  });
  texto.value = '';
  removerArquivo();
}

async function iniciarGravacaoDeAudio() {
  if (gravando.value) return;
  await iniciarGravacao();
}

async function pararGravacaoDeAudio() {
  if (!gravando.value) return;
  const blob = await pararGravacao();
  if (blob) {
    emit('enviar', {
      conteudo: '🎤 Áudio',
      arquivo: blob,
      tipoConteudo: 'audio',
      respondeMensagemId: props.mensagemRespondida?.id,
    });
  }
}

function inserirTexto(valor: string) {
  texto.value = valor;
}

defineExpose({ inserirTexto });
</script>

<template>
  <div>
    <div class="px-6 pt-2">
      <ReplyPreview
        :mensagem-respondida="mensagemRespondida"
        :cancelavel="true"
        @cancelar="$emit('cancelarResposta')"
      />
    </div>

    <div v-if="arquivoSelecionado" class="mb-3 mx-6 p-2 bg-dn-surface rounded flex items-center justify-between">
      <span class="text-sm text-gray-700 truncate">{{ arquivoSelecionado.name }}</span>
      <button type="button" class="text-red-500 hover:text-red-700 ml-2" @click="removerArquivo">✕</button>
    </div>

    <form
      class="flex items-end space-x-2 px-6 py-4 bg-dn-surface border-t border-dn-border"
      @submit.prevent="enviarTexto"
    >
      <input
        ref="fileInput"
        type="file"
        class="hidden"
        accept=".pdf,.doc,.docx,.xls,.xlsx,.jpg,.jpeg,.png,.gif,.txt"
        @change="selecionarArquivo"
      />
      <input ref="cameraInput" type="file" class="hidden" accept="image/*" capture="environment" @change="selecionarArquivo" />

      <button type="button" class="p-2 text-gray-500 hover:text-gray-700" title="Anexar arquivo" @click="fileInput?.click()">
        📎
      </button>
      <button type="button" class="p-2 text-gray-500 hover:text-gray-700" title="Tirar foto" @click="cameraInput?.click()">
        📷
      </button>

      <textarea
        v-model="texto"
        rows="1"
        class="flex-1 border border-dn-border bg-white text-gray-900 rounded-full px-4 py-2 resize-none focus:outline-none focus:ring-1 focus:ring-primary-500 sm:text-sm"
        placeholder="Digite sua mensagem..."
        @keydown.enter.exact.prevent="enviarTexto"
        @keydown.enter.shift.exact="texto += '\n'"
      ></textarea>

      <button
        v-if="podeEnviarTexto"
        type="submit"
        :disabled="enviando"
        class="p-3 rounded-full bg-primary-600 text-white disabled:opacity-50"
        title="Enviar"
      >
        ➤
      </button>
      <button
        v-else
        type="button"
        class="p-3 rounded-full select-none"
        :class="gravando ? 'bg-red-500 text-white' : 'bg-primary-600 text-white'"
        title="Segure para gravar áudio"
        @mousedown="iniciarGravacaoDeAudio"
        @mouseup="pararGravacaoDeAudio"
        @mouseleave="pararGravacaoDeAudio"
        @touchstart.prevent="iniciarGravacaoDeAudio"
        @touchend.prevent="pararGravacaoDeAudio"
      >
        {{ gravando ? '⏹' : '🎤' }}
      </button>
    </form>
  </div>
</template>
