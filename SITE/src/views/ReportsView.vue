<template>
  <AppLayout>
    <div class="mx-auto max-w-7xl space-y-6 px-4 py-6 sm:px-6 md:px-8">
      <!-- Cabeçalho -->
      <div class="flex flex-col gap-4 md:flex-row md:items-end md:justify-between">
        <div class="min-w-0">
          <h1 class="text-2xl font-semibold tracking-tight text-dn-textPrimary sm:text-3xl">
            Relatórios
          </h1>
          <p class="mt-1 text-sm text-dn-textSecondary">
            Processe as solicitações de relatório enviadas pelos clientes
          </p>
        </div>
        <div class="flex items-center gap-3">
          <DnBadge tone="warning">{{ solicitacoesPendentes.length }} pendentes</DnBadge>
          <DnButton variant="secondary" @click="loadSolicitacoes">
            <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15" />
            </svg>
            Atualizar
          </DnButton>
        </div>
      </div>

      <!-- Carregando -->
      <DnCard v-if="loading" class="flex justify-center">
        <div class="h-8 w-8 animate-spin rounded-pill border-2 border-dn-border border-t-dn-action" role="status" aria-label="Carregando"></div>
      </DnCard>

      <!-- Lista de solicitações -->
      <DnCard v-else-if="solicitacoesPendentes.length > 0" :padded="false">
        <ul class="divide-y divide-dn-border">
          <li
            v-for="solicitacao in solicitacoesPendentes"
            :key="solicitacao.id"
            class="flex flex-col gap-4 px-5 py-4 transition-colors hover:bg-dn-surfaceRaised sm:flex-row sm:items-center sm:justify-between"
          >
            <div class="flex min-w-0 items-start gap-4">
              <div class="flex h-10 w-10 flex-shrink-0 items-center justify-center rounded-button bg-dn-surfaceRaised text-dn-textPrimary">
                <svg class="h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
                </svg>
              </div>
              <div class="min-w-0">
                <div class="flex flex-wrap items-center gap-2">
                  <span class="truncate text-sm font-semibold text-dn-textPrimary">{{ solicitacao.cliente_cnpj }}</span>
                  <DnBadge :tone="solicitacao.status === 'pendente' ? 'warning' : 'neutral'">
                    {{ solicitacao.status.toUpperCase() }}
                  </DnBadge>
                  <DnBadge tone="neutral">
                    {{ solicitacao.tipo_periodo === 'dia_unico' ? 'Dia único' : 'Intervalo' }}
                  </DnBadge>
                </div>
                <div class="mt-1 space-y-0.5 text-sm text-dn-textSecondary">
                  <p><span class="font-medium text-dn-textPrimary">Período:</span> {{ formatPeriodo(solicitacao) }}</p>
                  <p><span class="font-medium text-dn-textPrimary">Solicitado em:</span> {{ formatDate(solicitacao.data_solicitacao) }}</p>
                  <p v-if="solicitacao.observacoes"><span class="font-medium text-dn-textPrimary">Observações:</span> {{ solicitacao.observacoes }}</p>
                </div>
              </div>
            </div>
            <div class="flex-shrink-0">
              <DnButton variant="primary" @click="abrirModalProcessamento(solicitacao)">
                Processar
              </DnButton>
            </div>
          </li>
        </ul>
      </DnCard>

      <!-- Estado vazio -->
      <DnCard v-else class="text-center">
        <div class="flex flex-col items-center py-8">
          <div class="flex h-14 w-14 items-center justify-center rounded-pill bg-dn-surfaceRaised">
            <svg class="h-7 w-7 text-dn-textSecondary" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
            </svg>
          </div>
          <h2 class="mt-4 text-base font-semibold text-dn-textPrimary">Nenhuma solicitação pendente</h2>
          <p class="mt-1 text-sm text-dn-textSecondary">Todas as solicitações estão processadas.</p>
        </div>
      </DnCard>
    </div>

    <!-- Modal de processamento -->
    <DnModal :modelValue="modalAberto" @update:modelValue="(v: boolean) => { if (!v) fecharModal() }">
      <h3 class="text-lg font-semibold text-dn-textPrimary">Processar Relatório</h3>

      <div v-if="solicitacaoSelecionada" class="mt-5 space-y-4">
        <div class="rounded-button bg-dn-surfaceRaised p-3 text-sm text-dn-textSecondary">
          <p><span class="font-medium text-dn-textPrimary">Cliente:</span> {{ solicitacaoSelecionada.cliente_cnpj }}</p>
          <p><span class="font-medium text-dn-textPrimary">Período:</span> {{ formatPeriodo(solicitacaoSelecionada) }}</p>
        </div>

        <form id="relatorio-form" class="max-h-[60vh] space-y-4 overflow-y-auto pr-1" @submit.prevent="processarRelatorio">
          <div
            v-for="(data, index) in datasParaProcessar"
            :key="index"
            class="rounded-card border border-dn-border p-4"
          >
            <h4 class="mb-3 text-sm font-semibold text-dn-textPrimary">{{ data.data_relatorio }}</h4>
            <div class="grid grid-cols-2 gap-3 sm:grid-cols-3">
              <label class="block">
                <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Crédito</span>
                <input
                  v-model.number="data.vendas_credito"
                  type="number"
                  step="0.01"
                  class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
                >
              </label>
              <label class="block">
                <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Débito</span>
                <input
                  v-model.number="data.vendas_debito"
                  type="number"
                  step="0.01"
                  class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
                >
              </label>
              <label class="block">
                <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">PIX</span>
                <input
                  v-model.number="data.vendas_pix"
                  type="number"
                  step="0.01"
                  class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
                >
              </label>
              <label class="block">
                <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Vale</span>
                <input
                  v-model.number="data.vendas_vale"
                  type="number"
                  step="0.01"
                  class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
                >
              </label>
              <label class="block">
                <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Dinheiro</span>
                <input
                  v-model.number="data.vendas_dinheiro"
                  type="number"
                  step="0.01"
                  class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
                >
              </label>
              <label class="block">
                <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Transferência</span>
                <input
                  v-model.number="data.vendas_transferencia"
                  type="number"
                  step="0.01"
                  class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
                >
              </label>
            </div>
          </div>
        </form>
      </div>

      <template #footer>
        <DnButton variant="secondary" @click="fecharModal">Cancelar</DnButton>
        <DnButton type="submit" variant="primary" form="relatorio-form" :disabled="processando">
          {{ processando ? 'Processando...' : 'Salvar Relatório' }}
        </DnButton>
      </template>
    </DnModal>
  </AppLayout>
</template>

<script setup lang="ts">
import { ref, onMounted } from 'vue'
import AppLayout from '@/components/AppLayout.vue'
import DnCard from '@/components/ui/DnCard.vue'
import DnButton from '@/components/ui/DnButton.vue'
import DnModal from '@/components/ui/DnModal.vue'
import DnBadge from '@/components/ui/DnBadge.vue'

const loading = ref(false)
const solicitacoesPendentes = ref([])
const modalAberto = ref(false)
const solicitacaoSelecionada = ref(null)
const datasParaProcessar = ref([])
const processando = ref(false)

const API_BASE_URL = 'https://api.dnotas.com.br:9999'

onMounted(() => {
  loadSolicitacoes()
})

async function loadSolicitacoes() {
  loading.value = true
  try {
    console.log('DEBUG SITE: Carregando solicitações de:', `${API_BASE_URL}/api/admin/solicitacoes/pendentes`)
    const response = await fetch(`${API_BASE_URL}/api/admin/solicitacoes/pendentes`)
    console.log('DEBUG SITE: Response status:', response.status)
    
    const data = await response.json()
    console.log('DEBUG SITE: Response data:', data)
    
    if (data.success) {
      solicitacoesPendentes.value = data.data
      console.log('DEBUG SITE: Solicitações carregadas:', data.data.length)
    } else {
      console.error('DEBUG SITE: API retornou success=false:', data)
    }
  } catch (error) {
    console.error('Erro ao carregar solicitações:', error)
  } finally {
    loading.value = false
  }
}

function formatPeriodo(solicitacao) {
  const inicio = new Date(solicitacao.data_inicio).toLocaleDateString('pt-BR')
  const fim = new Date(solicitacao.data_fim).toLocaleDateString('pt-BR')
  
  if (solicitacao.tipo_periodo === 'dia_unico') {
    return inicio
  } else {
    return `${inicio} até ${fim}`
  }
}

function formatDate(dateString) {
  return new Date(dateString).toLocaleString('pt-BR')
}

function abrirModalProcessamento(solicitacao) {
  solicitacaoSelecionada.value = solicitacao
  modalAberto.value = true
  
  // Gerar datas para processamento
  const dataInicio = new Date(solicitacao.data_inicio)
  const dataFim = new Date(solicitacao.data_fim)
  const datas = []
  
  const current = new Date(dataInicio)
  while (current <= dataFim) {
    datas.push({
      data_relatorio: current.toISOString().split('T')[0],
      vendas_credito: 0,
      vendas_debito: 0,
      vendas_pix: 0,
      vendas_vale: 0,
      vendas_dinheiro: 0,
      vendas_transferencia: 0
    })
    current.setDate(current.getDate() + 1)
  }
  
  datasParaProcessar.value = datas
}

function fecharModal() {
  modalAberto.value = false
  solicitacaoSelecionada.value = null
  datasParaProcessar.value = []
}

async function processarRelatorio() {
  if (!solicitacaoSelecionada.value) return
  
  processando.value = true
  try {
    const response = await fetch(`${API_BASE_URL}/api/admin/relatorios/processar/${solicitacaoSelecionada.value.id}`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({
        relatorios_dados: datasParaProcessar.value,
        processado_por: 'Sistema' // TODO: pegar usuário logado
      })
    })
    
    const data = await response.json()
    
    if (data.success) {
      alert('Relatório processado com sucesso!')
      fecharModal()
      loadSolicitacoes() // Recarregar lista
    } else {
      throw new Error(data.error)
    }
  } catch (error) {
    console.error('Erro ao processar relatório:', error)
    alert('Erro ao processar relatório: ' + error.message)
  } finally {
    processando.value = false
  }
}
</script>