<template>
  <AppLayout>
    <div class="flex h-full bg-dn-bg">
      <!-- Sidebar de conversas -->
      <div class="w-80 bg-dn-surface border-r border-dn-border flex flex-col">
        <!-- Header da sidebar -->
        <div class="px-4 py-6 border-b border-dn-border">
          <div class="flex items-center justify-between">
            <h2 class="text-lg font-medium text-gray-900">Atendimentos</h2>
            <div class="flex items-center space-x-2">
              <button
                type="button"
                title="Finalizados"
                @click="abaAtiva = abaAtiva === 'finalizado' ? 'aberto' : 'finalizado'"
                :class="[
                  'relative flex items-center justify-center w-8 h-8 rounded-full bg-dn-surfaceRaised transition-colors',
                  abaAtiva === 'finalizado'
                    ? 'text-dn-textPrimary ring-2 ring-dn-action'
                    : 'text-dn-textSecondary hover:text-dn-textPrimary'
                ]"
              >
                <CheckIcon class="h-4 w-4" />
                <span
                  v-if="contagemPorStatus.finalizado > 0"
                  class="absolute -top-1 -right-1 flex items-center justify-center h-4 min-w-[1rem] px-1 rounded-pill bg-dn-action text-dn-onAction text-[10px] font-medium leading-none"
                >{{ contagemPorStatus.finalizado }}</span>
              </button>
              <button
                @click="toggleAtendimentoStatus"
                :class="[
                  'flex items-center px-3 py-1 rounded-full text-xs font-medium transition-colors',
                  funcionarioAtivo
                    ? 'bg-green-100 text-green-800'
                    : 'bg-gray-100 text-gray-800'
                ]"
              >
                <div
                  :class="[
                    'w-2 h-2 rounded-full mr-2',
                    funcionarioAtivo ? 'bg-green-500' : 'bg-gray-400'
                  ]"
                ></div>
                {{ funcionarioAtivo ? 'Online' : 'Offline' }}
              </button>
            </div>
          </div>

          <!-- Filtros -->
          <div class="mt-4 space-y-3">
            <div class="relative">
              <input
                v-model="searchQuery"
                type="text"
                class="block w-full pl-3 pr-10 py-2 border border-dn-border rounded-md leading-5 bg-white text-gray-900 placeholder-gray-400 focus:outline-none focus:ring-1 focus:ring-primary-500 focus:border-primary-500 sm:text-sm"
                placeholder="Buscar cliente..."
              />
              <div class="absolute inset-y-0 right-0 pr-3 flex items-center pointer-events-none">
                <SearchIcon class="h-5 w-5 text-gray-400" aria-hidden="true" />
              </div>
            </div>

            <DnTabs :tabs="tabsStatus" v-model="abaAtiva" />

            <select
              v-model="filtroPrioridade"
              class="w-full py-2 px-3 border border-dn-border bg-white text-gray-900 rounded-md shadow-sm focus:outline-none focus:ring-primary-500 focus:border-primary-500 text-sm"
            >
              <option value="">Todas as filas</option>
              <option value="normal">Normal</option>
              <option value="alta">Alta</option>
              <option value="urgente">Urgente</option>
            </select>
          </div>
        </div>

        <!-- Lista de conversas -->
        <div class="flex-1 overflow-y-auto">
          <div v-if="loading" class="p-4 text-center text-gray-400">
            Carregando conversas...
          </div>

          <div v-else-if="conversasFiltradas.length === 0" class="p-4 text-center text-gray-400">
            Nenhuma conversa encontrada
          </div>

          <div v-else>
            <ConversationListItem
              v-for="conversa in conversasFiltradas"
              :key="conversa.id"
              :conversa="conversa"
              :selecionada="conversaSelecionada?.id === conversa.id"
              @selecionar="selecionarConversa(conversa)"
              @assumir="assumirAtendimentoDaLista(conversa)"
              @finalizar="finalizarConversaDaLista(conversa)"
            />
          </div>
        </div>
      </div>

      <!-- Área do chat -->
      <div class="flex-1 flex flex-col">
        <!-- Estado vazio -->
        <div v-if="!conversaSelecionada" class="flex-1 flex items-center justify-center bg-dn-bg">
          <div class="text-center">
            <ChatIcon class="mx-auto h-12 w-12 text-gray-400" />
            <h3 class="mt-2 text-sm font-medium text-gray-900">Selecione uma conversa</h3>
            <p class="mt-1 text-sm text-gray-500">
              Escolha uma conversa na lista para começar o atendimento.
            </p>
          </div>
        </div>

        <!-- Chat ativo -->
        <div v-else class="flex-1 flex flex-col">
          <!-- Header do chat -->
          <div class="px-6 py-4 border-b border-dn-border bg-dn-surface">
            <div class="flex items-center justify-between">
              <div class="flex items-center space-x-3">
                <div class="flex-shrink-0">
                  <div class="h-10 w-10 rounded-full bg-primary-600 flex items-center justify-center">
                    <span class="text-white text-sm font-medium">
                      {{ (conversaSelecionada.cliente_nome || '?').charAt(0).toUpperCase() }}
                    </span>
                  </div>
                </div>
                <div>
                  <h3 class="text-lg font-medium text-gray-900">
                    {{ conversaSelecionada.cliente_nome }}
                  </h3>
                  <p class="text-sm text-gray-500">
                    {{ conversaSelecionada.titulo }}
                  </p>
                </div>
              </div>

              <div class="flex items-center space-x-2">
                <!-- Assumir atendimento -->
                <button
                  v-if="!conversaSelecionada.atendente_nome"
                  @click="assumirAtendimento"
                  :disabled="assumindoAtendimento"
                  class="inline-flex items-center px-3 py-2 border border-transparent text-sm leading-4 font-medium rounded-md text-white bg-primary-600 hover:bg-primary-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-primary-500 disabled:opacity-50"
                >
                  <UserAddIcon class="h-4 w-4 mr-2" />
                  {{ assumindoAtendimento ? 'Assumindo...' : 'Assumir' }}
                </button>

                <!-- Finalizar conversa -->
                <button
                  v-if="conversaSelecionada.atendente_nome && conversaSelecionada.status !== 'finalizado'"
                  @click="finalizarConversa"
                  :disabled="finalizandoConversa"
                  class="inline-flex items-center px-3 py-2 border border-dn-border text-sm leading-4 font-medium rounded-md text-gray-700 bg-white hover:bg-dn-bg focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-primary-500"
                >
                  <CheckIcon class="h-4 w-4 mr-2" />
                  {{ finalizandoConversa ? 'Finalizando...' : 'Finalizar' }}
                </button>

                <!-- Menu de opções -->
                <div class="relative" ref="menuRef">
                  <button
                    @click="mostrarMenu = !mostrarMenu"
                    class="p-2 text-gray-400 hover:text-gray-600 focus:outline-none focus:ring-2 focus:ring-primary-500 rounded-md"
                  >
                    <DotsVerticalIcon class="h-5 w-5" />
                  </button>

                  <!-- Menu dropdown -->
                  <div
                    v-if="mostrarMenu"
                    class="absolute right-0 mt-2 w-48 bg-white rounded-md shadow-lg ring-1 ring-black ring-opacity-5 z-10"
                  >
                    <div class="py-1">
                      <button
                        @click="mostrarTemplates = true; mostrarMenu = false"
                        class="w-full text-left px-4 py-2 text-sm text-gray-700 hover:bg-gray-100"
                      >
                        <TemplateIcon class="inline h-4 w-4 mr-2" />
                        Templates
                      </button>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>

          <!-- Área de mensagens -->
          <div
            ref="mensagensContainer"
            class="flex-1 overflow-y-auto p-6 bg-dn-bg space-y-4"
          >
            <div v-if="carregandoMensagens" class="text-center text-gray-400">
              Carregando mensagens...
            </div>

            <ChatBubble
              v-for="mensagem in mensagens"
              :key="mensagem.id"
              :mensagem="mensagem"
              :mensagem-respondida="mensagemRespondidaDe(mensagem)"
              @responder="mensagemRespondida = mensagem"
            />
          </div>

          <!-- Composer -->
          <ChatComposer
            v-if="conversaSelecionada.status !== 'finalizado'"
            :key="conversaSelecionada.id"
            ref="composerRef"
            :mensagem-respondida="mensagemRespondida"
            :enviando="enviandoMensagem"
            @enviar="aoEnviarComposer"
            @cancelar-resposta="mensagemRespondida = null"
          />
          <div v-else class="px-6 py-4 bg-dn-surface border-t border-dn-border text-center text-sm text-gray-500">
            Esta conversa foi finalizada.
          </div>
        </div>
      </div>
    </div>

    <!-- Modal de Templates -->
    <div v-if="mostrarTemplates" class="fixed inset-0 bg-gray-600 bg-opacity-50 overflow-y-auto h-full w-full z-50">
      <div class="relative top-20 mx-auto p-5 border w-96 shadow-lg rounded-md bg-white">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-medium text-gray-900">Templates de Mensagens</h3>
          <button @click="mostrarTemplates = false" class="text-gray-400 hover:text-gray-600">
            <XIcon class="h-5 w-5" />
          </button>
        </div>

        <div class="space-y-2">
          <button
            v-for="template in templates"
            :key="template.id"
            @click="usarTemplate(template)"
            class="w-full text-left p-3 hover:bg-gray-50 rounded border"
          >
            <p class="font-medium text-sm text-gray-900">{{ template.titulo }}</p>
            <p class="text-xs text-gray-500 mt-1">{{ template.conteudo.substring(0, 100) }}...</p>
          </button>
        </div>
      </div>
    </div>
  </AppLayout>
</template>

<script setup lang="ts">
import { ref, computed, onMounted, nextTick, watch, onUnmounted, inject } from 'vue'
import type { RealtimeChannel } from '@supabase/supabase-js'
import { useAuthStore } from '@/stores/auth'
import { useNotifications } from '@/composables/useNotifications'
import { criarClienteRealtime } from '@/services/supabaseRealtime'
import { useChatRealtime } from '@/composables/useChatRealtime'
import * as chatApi from '@/services/chatApi'
import AppLayout from '@/components/AppLayout.vue'
import DnTabs from '@/components/ui/DnTabs.vue'
import ConversationListItem from '@/components/chat/ConversationListItem.vue'
import ChatBubble from '@/components/chat/ChatBubble.vue'
import ChatComposer from '@/components/chat/ChatComposer.vue'
import {
  SearchIcon,
  ChatIcon,
  DotsVerticalIcon,
  UserAddIcon,
  CheckIcon,
  TemplateIcon,
  XIcon
} from '@heroicons/vue/outline'

// Interfaces
interface Conversa {
  id: string
  cliente_cnpj?: string
  cliente_nome?: string
  titulo?: string
  status: string
  prioridade?: string
  atendente_nome?: string | null
  ultima_mensagem_em?: string
  mensagens_nao_lidas?: number
  ultima_mensagem?: string
  total_mensagens?: number
  created_at?: string
}

interface Mensagem {
  id: string
  remetente_tipo: string
  remetente_nome?: string
  conteudo: string
  tipo_conteudo?: string
  arquivo_nome?: string | null
  arquivo_url?: string | null
  responde_mensagem_id?: string | null
  created_at: string
}

interface Template {
  id: string
  titulo: string
  conteudo: string
  categoria: string
}

// Store e composables
const authStore = useAuthStore()
const { requestPermission, notifyNewMessage, checkSupport } = useNotifications()

const clienteRealtime = criarClienteRealtime()
const { ouvirConversas, ouvirMensagens, encerrar } = useChatRealtime(clienteRealtime)
let canalConversas: RealtimeChannel | null = null
let canalMensagens: RealtimeChannel | null = null

// Fornecido por AppLayout (ver provide('atendimentoGlobal', ...)); fallback
// seguro porque o ChatView pode em teoria montar sem o AppLayout real (ex.:
// testes que stubam AppLayout por inteiro, como ChatView.test.ts faz via
// config.global.stubs em src/test/setup.ts).
const atendimentoGlobal = inject<{
  pausarNotificacaoResposta?: () => void
  retomarNotificacaoResposta?: () => void
} | null>('atendimentoGlobal', null)

// Estado reativo
const searchQuery = ref('')
// Começa em 'aberto' (Aguardando): com '' (sem filtro) os finalizados
// apareciam misturados com os em aberto logo ao entrar na tela, dando a
// impressão de que a tela "abria direto nos finalizados" (bug relatado).
const abaAtiva = ref('aberto')
const filtroPrioridade = ref('')
const conversas = ref<Conversa[]>([])
const conversaSelecionada = ref<Conversa | null>(null)
const mensagens = ref<Mensagem[]>([])
const mensagemRespondida = ref<Mensagem | null>(null)
const templates = ref<Template[]>([])
const funcionarioAtivo = ref(authStore.user?.atendimento_ativo ?? false)

// Estado de loading
const loading = ref(false)
const carregandoMensagens = ref(false)
const enviandoMensagem = ref(false)
const assumindoAtendimento = ref(false)
const finalizandoConversa = ref(false)

// UI state
const mostrarMenu = ref(false)
const mostrarTemplates = ref(false)

// Refs
const mensagensContainer = ref<HTMLElement | null>(null)
const menuRef = ref<HTMLElement | null>(null)
const composerRef = ref<InstanceType<typeof ChatComposer> | null>(null)

// Computed
const filialId = computed(() => {
  return authStore.user?.organizacao_id === 'matriz-master'
    ? '11111111-1111-1111-1111-111111111111'
    : authStore.user?.organizacao_id
})

// A aba "Atendendo" junta em_atendimento + aguardando_cliente: do ponto de
// vista do atendente, aguardando_cliente é uma conversa que ele já assumiu
// e só está esperando o cliente responder — continua sendo trabalho ativo
// dele, não deveria desaparecer da fila de trabalho assim que ele navega
// pelas abas (o dropdown antigo tinha uma opção dedicada pra esse status;
// a fila de abas precisa de um lugar equivalente pra não escondê-lo).
const STATUS_ABA_ATENDENDO = ['em_atendimento', 'aguardando_cliente']

const contagemPorStatus = computed(() => {
  const contagem: Record<string, number> = { aberto: 0, em_atendimento: 0, finalizado: 0 }
  for (const conv of conversas.value) {
    if (STATUS_ABA_ATENDENDO.includes(conv.status)) {
      contagem.em_atendimento++
    } else if (contagem[conv.status] !== undefined) {
      contagem[conv.status]++
    }
  }
  return contagem
})

// "Finalizados" não é uma aba do DnTabs: com 3 abas + o seletor de fila
// competindo pela largura fixa de 320px da sidebar, o texto da 3ª aba
// estourava pra fora da caixa (bug relatado). Virou um botão-ícone (CheckIcon)
// no cabeçalho, que ainda seta abaAtiva = 'finalizado' do mesmo jeito.
const tabsStatus = computed(() => [
  { value: 'aberto', label: 'Aguardando', count: contagemPorStatus.value.aberto },
  { value: 'em_atendimento', label: 'Atendendo', count: contagemPorStatus.value.em_atendimento },
])

const conversasFiltradas = computed(() => {
  let resultado = conversas.value

  if (searchQuery.value) {
    resultado = resultado.filter(conv =>
      (conv.cliente_nome || '').toLowerCase().includes(searchQuery.value.toLowerCase()) ||
      (conv.titulo || '').toLowerCase().includes(searchQuery.value.toLowerCase())
    )
  }

  if (abaAtiva.value === 'em_atendimento') {
    resultado = resultado.filter(conv => STATUS_ABA_ATENDENDO.includes(conv.status))
  } else if (abaAtiva.value) {
    resultado = resultado.filter(conv => conv.status === abaAtiva.value)
  }

  if (filtroPrioridade.value) {
    resultado = resultado.filter(conv => (conv.prioridade || 'normal') === filtroPrioridade.value)
  }

  return [...resultado].sort((a, b) => {
    if ((a.mensagens_nao_lidas || 0) > 0 && (b.mensagens_nao_lidas || 0) === 0) return -1
    if ((a.mensagens_nao_lidas || 0) === 0 && (b.mensagens_nao_lidas || 0) > 0) return 1

    return new Date(b.ultima_mensagem_em || 0).getTime() - new Date(a.ultima_mensagem_em || 0).getTime()
  })
})

// Métodos auxiliares
function mensagemRespondidaDe(mensagem: Mensagem): Mensagem | null {
  if (!mensagem.responde_mensagem_id) return null
  return mensagens.value.find(m => m.id === mensagem.responde_mensagem_id) || null
}

function adicionarMensagem(mensagem: Mensagem) {
  if (mensagens.value.some(m => m.id === mensagem.id)) return
  mensagens.value.push(mensagem)
}

// A coluna real em chat_conversations é mensagens_nao_lidas_atendente — a
// RPC usada pelo REST (buscar_conversas_atendimento) apelida pra
// mensagens_nao_lidas, mas o Realtime entrega a linha crua da tabela, com o
// nome de coluna original. Sem esse mapeamento o badge de não lidas e a
// notificação de nova mensagem nunca disparavam via Realtime (achado da
// revisão final).
function normalizarConversaRealtime(linha: Partial<Conversa> & { id: string }): Partial<Conversa> & { id: string } {
  const normalizada: any = { ...linha }
  if (normalizada.mensagens_nao_lidas === undefined && normalizada.mensagens_nao_lidas_atendente !== undefined) {
    normalizada.mensagens_nao_lidas = normalizada.mensagens_nao_lidas_atendente
  }
  return normalizada
}

function aoReceberConversa(linha: Partial<Conversa> & { id: string }) {
  const index = conversas.value.findIndex(c => c.id === linha.id)
  if (index >= 0) {
    conversas.value[index] = { ...conversas.value[index], ...linha }
  } else {
    conversas.value.push(linha as Conversa)
  }

  if (conversaSelecionada.value?.id === linha.id) {
    conversaSelecionada.value = { ...conversaSelecionada.value, ...linha }
  }
}

// Dono (super_admin da matriz) vê os chamados de todas as filiais, não só
// a dele — o backend confere o token antes de aplicar isso.
const ehDono = computed(() => authStore.user?.organizacao_id === 'matriz-master' && authStore.user?.role === 'super_admin')

// Métodos principais
const carregarConversas = async () => {
  if (!filialId.value) return
  loading.value = true
  try {
    const params = ehDono.value ? { todas_filiais: 'true' } : undefined
    const data = await chatApi.buscarConversasAtendimento(filialId.value, params, authStore.token || undefined)
    // Se o backend respondeu com erro (ex.: 500), data.success vem false e
    // data.data vem undefined — sobrescrever conversas.value com [] aqui
    // apagaria da tela qualquer conversa que o Realtime já tinha entregue
    // segundos antes (sintoma relatado: badge de "Aguardando" pisca 1 e
    // volta pra 0). Em caso de erro, mantém a lista atual em vez de zerar.
    if (data?.success === false) {
      console.error('Erro ao carregar conversas:', data.error || data.details)
    } else {
      conversas.value = data.data || []
    }
  } catch (error) {
    console.error('Erro ao carregar conversas:', error)
  } finally {
    loading.value = false
  }
}

const selecionarConversa = async (conversa: Conversa) => {
  // Fecha o canal da conversa anterior e assina o da nova ANTES de qualquer
  // await — numa troca rápida entre conversas, se isso ficasse depois de um
  // await, a resposta mais lenta de uma conversa já abandonada podia chegar
  // por último e deixar o canal (e a tela) grudados na conversa errada
  // (achado da revisão final).
  if (canalMensagens) encerrar(canalMensagens)
  conversaSelecionada.value = conversa
  mensagemRespondida.value = null
  mensagens.value = []

  canalMensagens = ouvirMensagens(conversa.id, (linha: Mensagem) => {
    if (conversaSelecionada.value?.id !== conversa.id) return
    adicionarMensagem(linha)
  })

  await carregarMensagens(conversa.id)

  if ((conversa.mensagens_nao_lidas || 0) > 0) {
    try {
      await chatApi.marcarComoLida(conversa.id, authStore.token || undefined)
    } catch (error) {
      console.error('Erro ao marcar como lida:', error)
    }
    if (conversaSelecionada.value?.id === conversa.id) {
      conversa.mensagens_nao_lidas = 0
    }
  }
}

const carregarMensagens = async (conversaId: string) => {
  carregandoMensagens.value = true
  try {
    const data = await chatApi.buscarMensagens(conversaId)
    // Resposta tardia de uma conversa que o usuário já trocou — descarta.
    if (conversaSelecionada.value?.id !== conversaId) return
    // Funde por id em vez de substituir a lista inteira: uma mensagem que
    // já chegou via Realtime enquanto essa busca estava no ar não pode ser
    // apagada por essa resposta (achado da revisão final).
    const recebidas: Mensagem[] = data.data || []
    for (const recebida of recebidas) {
      adicionarMensagem(recebida)
    }
    await scrollToBottom()
  } catch (error) {
    console.error('Erro ao carregar mensagens:', error)
  } finally {
    carregandoMensagens.value = false
  }
}

const aoEnviarComposer = async (payload: { conteudo: string; arquivo?: File | Blob; tipoConteudo: string; respondeMensagemId?: string; aoConcluir: (sucesso: boolean) => void }) => {
  if (!conversaSelecionada.value) {
    payload.aoConcluir(false)
    return
  }

  const conversaId = conversaSelecionada.value.id
  enviandoMensagem.value = true
  let sucesso = false
  try {
    const data = await chatApi.enviarMensagemFuncionario({
      conversaId,
      funcionarioId: authStore.user?.id || '',
      funcionarioNome: authStore.user?.nome || '',
      conteudo: payload.conteudo,
      tipoConteudo: payload.tipoConteudo,
      respondeMensagemId: payload.respondeMensagemId,
      arquivo: payload.arquivo,
      token: authStore.token || undefined,
    })
    sucesso = !!data?.success
    if (sucesso) {
      mensagemRespondida.value = null
      await carregarMensagens(conversaId)
    } else {
      console.error('Erro ao enviar mensagem:', data?.error)
    }
  } catch (error) {
    console.error('Erro ao enviar mensagem:', error)
  } finally {
    enviandoMensagem.value = false
    payload.aoConcluir(sucesso)
  }
}

const assumirAtendimento = async () => {
  if (!conversaSelecionada.value) return

  const conversaId = conversaSelecionada.value.id
  assumindoAtendimento.value = true
  try {
    const data = await chatApi.assumirAtendimento(
      conversaId,
      authStore.user?.id || '',
      authStore.user?.nome || '',
      authStore.token || undefined,
    )
    if (data?.success) {
      if (conversaSelecionada.value?.id === conversaId) {
        conversaSelecionada.value.atendente_nome = authStore.user?.nome || ''
        conversaSelecionada.value.status = 'em_atendimento'
      }
      aoReceberConversa({ id: conversaId, status: 'em_atendimento', atendente_nome: authStore.user?.nome || '' })
    } else {
      console.error('Erro ao assumir atendimento:', data?.error)
    }
  } catch (error) {
    console.error('Erro ao assumir atendimento:', error)
  } finally {
    assumindoAtendimento.value = false
  }
}

const assumirAtendimentoDaLista = async (conversa: Conversa) => {
  try {
    const data = await chatApi.assumirAtendimento(
      conversa.id,
      authStore.user?.id || '',
      authStore.user?.nome || '',
      authStore.token || undefined,
    )
    if (data?.success) {
      aoReceberConversa({ id: conversa.id, status: 'em_atendimento', atendente_nome: authStore.user?.nome || '' })
    } else {
      console.error('Erro ao assumir atendimento:', data?.error)
    }
  } catch (error) {
    console.error('Erro ao assumir atendimento:', error)
  }
}

const finalizarConversaDaLista = async (conversa: Conversa) => {
  try {
    // finalizar_conversa só deixa finalizar quem já assumiu — assume antes,
    // em sequência, pra funcionar direto da lista sem abrir a conversa.
    const assumir = await chatApi.assumirAtendimento(
      conversa.id,
      authStore.user?.id || '',
      authStore.user?.nome || '',
      authStore.token || undefined,
    )
    if (!assumir?.success) {
      console.error('Erro ao assumir atendimento antes de finalizar:', assumir?.error)
      return
    }

    const data = await chatApi.finalizarConversa(conversa.id, authStore.user?.id || '', authStore.token || undefined)
    if (data?.success) {
      aoReceberConversa({ id: conversa.id, status: 'finalizado', atendente_nome: authStore.user?.nome || '' })
    } else {
      console.error('Erro ao finalizar conversa:', data?.error)
    }
  } catch (error) {
    console.error('Erro ao finalizar conversa da lista:', error)
  }
}

const finalizarConversa = async () => {
  if (!conversaSelecionada.value) return

  const conversaId = conversaSelecionada.value.id
  finalizandoConversa.value = true
  try {
    const data = await chatApi.finalizarConversa(conversaId, authStore.user?.id || '', authStore.token || undefined)
    if (data?.success) {
      if (conversaSelecionada.value?.id === conversaId) {
        conversaSelecionada.value.status = 'finalizado'
      }
      aoReceberConversa({ id: conversaId, status: 'finalizado' })
    } else {
      console.error('Erro ao finalizar conversa:', data?.error)
    }
  } catch (error) {
    console.error('Erro ao finalizar conversa:', error)
  } finally {
    finalizandoConversa.value = false
  }
}

const toggleAtendimentoStatus = async () => {
  try {
    const response = await fetch(`${import.meta.env.VITE_API_URL}/api/funcionarios/${authStore.user?.id}/toggle-status`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authStore.token}`
      },
      body: JSON.stringify({
        atendimento_ativo: !funcionarioAtivo.value
      })
    })

    if (response.ok) {
      funcionarioAtivo.value = !funcionarioAtivo.value
    }
  } catch (error) {
    console.error('Erro ao alterar status:', error)
  }
}

const carregarTemplates = async () => {
  if (!filialId.value) return
  try {
    const response = await fetch(`${import.meta.env.VITE_API_URL}/api/chat/templates/${filialId.value}`)

    if (response.ok) {
      const data = await response.json()
      templates.value = data.data || []
    }
  } catch (error) {
    console.error('Erro ao carregar templates:', error)
  }
}

const usarTemplate = (template: Template) => {
  composerRef.value?.inserirTexto(template.conteudo)
  mostrarTemplates.value = false
}

const scrollToBottom = async () => {
  await nextTick()
  if (mensagensContainer.value) {
    mensagensContainer.value.scrollTop = mensagensContainer.value.scrollHeight
  }
}

// Click outside para fechar menu
const handleClickOutside = (event: Event) => {
  if (menuRef.value && !menuRef.value.contains(event.target as Node)) {
    mostrarMenu.value = false
  }
}

// Lifecycle
onMounted(async () => {
  // Enquanto o chat está montado, a notificação genérica de "cliente
  // respondeu" do useAtendimentoGlobal fica pausada — este componente já
  // notifica isso (com nome do cliente/prévia da mensagem) logo abaixo, e
  // já sabe suprimir quando a conversa está selecionada.
  atendimentoGlobal?.pausarNotificacaoResposta?.()

  checkSupport()
  // Não pode travar o carregamento da fila: se a permissão de notificação
  // do navegador estiver "default" (sem resposta do usuário), a Promise de
  // requestPermission só resolve quando/se o usuário reagir ao prompt do
  // Chrome — enquanto isso, nada além de notificação deveria ficar parado.
  requestPermission()

  await carregarConversas()
  await carregarTemplates()

  canalConversas = ouvirConversas('filial_id', filialId.value || '', (linhaCrua: Partial<Conversa> & { id: string }) => {
    const linha = normalizarConversaRealtime(linhaCrua)
    const eraNova = !conversas.value.some(c => c.id === linha.id)
    aoReceberConversa(linha)

    if (eraNova) {
      // A linha crua da tabela não traz cliente_nome/ultima_mensagem (são
      // derivados via join/subquery só na RPC do REST) — busca a versão
      // completa em segundo plano, sem travar a UI otimista.
      carregarConversas()
    } else if (conversaSelecionada.value?.id !== linha.id && (linha.mensagens_nao_lidas || 0) > 0) {
      notifyNewMessage(linha.cliente_nome || '', linha.ultima_mensagem || 'Nova mensagem')
    }
  })

  document.addEventListener('click', handleClickOutside)
})

onUnmounted(() => {
  if (canalConversas) encerrar(canalConversas)
  if (canalMensagens) encerrar(canalMensagens)
  document.removeEventListener('click', handleClickOutside)
  atendimentoGlobal?.retomarNotificacaoResposta?.()
})

// Watch para scroll automático
watch(mensagens, () => {
  scrollToBottom()
}, { deep: true })
</script>
