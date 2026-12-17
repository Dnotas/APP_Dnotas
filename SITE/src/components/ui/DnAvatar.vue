<script setup lang="ts">
import { computed } from 'vue'

const props = defineProps<{
  nome: string
}>()

const initials = computed(() => {
  const parts = props.nome.trim().split(/\s+/).filter(Boolean)
  return parts
    .slice(0, 2)
    .map((part) => part[0]?.toUpperCase() ?? '')
    .join('')
})
</script>

<template>
  <div
    class="inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-dn-surfaceRaised text-xs font-semibold text-dn-textPrimary"
  >{{ initials }}</div>
</template>
