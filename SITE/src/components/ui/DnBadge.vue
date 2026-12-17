<script setup lang="ts">
defineProps<{
  tone: 'success' | 'danger' | 'warning' | 'neutral'
}>()
</script>

<template>
  <span
    class="inline-flex items-center rounded-pill px-2.5 py-1 text-xs font-medium"
    :class="{
      'bg-success-50 text-success-600': tone === 'success',
      'bg-danger-50 text-danger-600': tone === 'danger',
      'bg-warning-50 text-warning-600': tone === 'warning',
      'bg-dn-surfaceRaised text-dn-textSecondary': tone === 'neutral',
    }"
  >
    <slot />
  </span>
</template>
