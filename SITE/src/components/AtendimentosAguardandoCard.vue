<script setup lang="ts">
import { computed, inject, type ComputedRef } from 'vue'
import DnCard from '@/components/ui/DnCard.vue'

// Lê a contagem mantida pelo AppLayout (única assinatura Realtime do site).
// Precisa ser filho do AppLayout (slot), senão não recebe o provide.
const atendimentoGlobal = inject<{ aguardandoCount: ComputedRef<number> } | null>(
  'atendimentoGlobal',
  null,
)
const aguardandoCount = computed(() => atendimentoGlobal?.aguardandoCount.value ?? 0)
</script>

<template>
  <DnCard>
    <p class="text-3xl font-bold tabular-nums text-dn-textPrimary">{{ aguardandoCount }}</p>
    <p class="mt-1 text-sm text-dn-textSecondary">Atendimentos aguardando</p>
  </DnCard>
</template>
