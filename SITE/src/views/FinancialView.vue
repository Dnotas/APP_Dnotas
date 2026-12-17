<template>
  <AppLayout>
    <div class="mx-auto flex max-w-7xl flex-col gap-6 px-4 py-6 sm:px-6 md:px-8">
      <!-- Cabeçalho -->
      <div class="min-w-0">
        <h1 class="text-2xl font-semibold tracking-tight text-dn-textPrimary sm:text-3xl">
          Financeiro
        </h1>
        <p class="mt-1 text-sm text-dn-textSecondary">
          Boletos e cobranças dos seus clientes
        </p>
      </div>

      <!-- Estado de construção -->
      <DnCard class="flex flex-col items-center gap-4 py-12 text-center">
        <div class="flex h-14 w-14 items-center justify-center rounded-button bg-dn-surfaceRaised text-dn-textPrimary">
          <CurrencyDollarIcon class="h-7 w-7" aria-hidden="true" />
        </div>
        <div>
          <h2 class="text-lg font-semibold text-dn-textPrimary">Financeiro</h2>
          <p class="mt-1 text-sm text-dn-textSecondary">
            Em construção — boletos e cobranças chegam em breve.
          </p>
        </div>
      </DnCard>
    </div>
  </AppLayout>
</template>

<script setup lang="ts">
import AppLayout from '@/components/AppLayout.vue'
import DnCard from '@/components/ui/DnCard.vue'
import { CurrencyDollarIcon } from '@heroicons/vue/outline'
</script>
