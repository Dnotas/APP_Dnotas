<script setup lang="ts">
import { ref, computed } from 'vue';
import ReplyPreview from './ReplyPreview.vue';
import { useAudioRecorder } from '@/composables/useAudioRecorder';
import { ehImagem } from './tipoAnexo';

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
  enviar: [
    payload: {
      conteudo: string;
      arquivo?: File | Blob;
      tipoConteudo: string;
      respondeMensagemId?: string;
      aoConcluir: (sucesso: boolean) => void;
    },
  ];
  cancelarResposta: [];
}>();

const texto = ref('');
const arquivoSelecionado = ref<File | null>(null);
const fileInput = ref<HTMLInputElement | null>(null);
const cameraInput = ref<HTMLInputElement | null>(null);
const duracaoGravacao = ref(0);
let cronometroId: ReturnType<typeof setInterval> | null = null;

function iniciarCronometro() {
  duracaoGravacao.value = 0;
  if (cronometroId) clearInterval(cronometroId);
  cronometroId = setInterval(() => {
    duracaoGravacao.value += 1;
  }, 1000);
}

function pararCronometro() {
  if (cronometroId) clearInterval(cronometroId);
  cronometroId = null;
}

function formatarDuracao(segundosTotais: number): string {
  const minutos = Math.floor(segundosTotais / 60);
  const segundos = (segundosTotais % 60).toString().padStart(2, '0');
  return `${minutos}:${segundos}`;
}

function enviarAudio(blob: Blob | null) {
  if (!blob) return;
  emit('enviar', {
    conteudo: '🎤 Áudio',
    arquivo: blob,
    tipoConteudo: 'audio',
    respondeMensagemId: props.mensagemRespondida?.id,
    aoConcluir: () => {},
  });
}

const {
  gravando,
  iniciar: iniciarGravacao,
  parar: pararGravacao,
} = useAudioRecorder({
  // Sem isso, o áudio gravado até o teto de 2 minutos era simplesmente
  // perdido — o parar() automático do composable resolvia um Blob que
  // ninguém escutava.
  aoAtingirLimite: (blob) => {
    pararCronometro();
    enviarAudio(blob);
  },
});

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
  const ehFoto = arquivoSelecionado.value !== null && ehImagem(arquivoSelecionado.value.name);
  // Foto sem legenda digitada usa um texto fixo (a bolha nunca mostra
  // legenda de foto, só a imagem — mesmo padrão do áudio) em vez do nome
  // do arquivo, que apareceria sem motivo caso o backend algum dia exiba
  // o campo conteudo em algum resumo/preview de lista.
  const conteudo = texto.value.trim() || (ehFoto ? '📷 Foto' : arquivoSelecionado.value!.name);
  const textoEnviado = texto.value;
  const arquivoEnviado = arquivoSelecionado.value;
  emit('enviar', {
    conteudo,
    arquivo: arquivoEnviado ?? undefined,
    tipoConteudo: !arquivoEnviado ? 'texto' : ehFoto ? 'imagem' : 'arquivo',
    respondeMensagemId: props.mensagemRespondida?.id,
    // Só limpa o campo quando o pai confirmar que o envio deu certo — se
    // limpar na hora (otimista) e a request falhar, o usuário perde o que
    // escreveu sem nem saber. Compara com o que foi enviado porque o
    // usuário pode ter digitado algo novo enquanto a request ainda corria.
    aoConcluir: (sucesso: boolean) => {
      if (!sucesso) return;
      if (texto.value === textoEnviado) texto.value = '';
      if (arquivoSelecionado.value === arquivoEnviado) removerArquivo();
    },
  });
}

// Entre o mousedown/touchstart e a gravação realmente começar, há um await
// (permissão do microfone). Se o usuário soltar antes disso resolver, o
// handler de soltar não pode simplesmente desistir — tem que lembrar de
// parar assim que a gravação de fato começar. `iniciandoGravacao` evita
// reentrância (outro mousedown enquanto já está esperando a permissão).
let iniciandoGravacao = false;
let pararAoIniciar = false;

async function iniciarGravacaoDeAudio() {
  if (gravando.value || iniciandoGravacao) return;
  iniciandoGravacao = true;
  pararAoIniciar = false;
  try {
    await iniciarGravacao();
  } catch (erro) {
    console.error('Erro ao iniciar gravação de áudio:', erro);
    iniciandoGravacao = false;
    return;
  }
  iniciandoGravacao = false;
  iniciarCronometro();
  if (pararAoIniciar) {
    pararAoIniciar = false;
    await pararGravacaoDeAudio();
  }
}

async function pararGravacaoDeAudio() {
  if (iniciandoGravacao) {
    pararAoIniciar = true;
    return;
  }
  if (!gravando.value) return;
  pararCronometro();
  const blob = await pararGravacao();
  enviarAudio(blob);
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
      <template v-else>
        <span v-if="gravando" class="flex items-center space-x-1 text-sm text-red-500 select-none">
          <span class="h-2 w-2 rounded-full bg-red-500"></span>
          <span>{{ formatarDuracao(duracaoGravacao) }}</span>
        </span>
        <button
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
      </template>
    </form>
  </div>
</template>
