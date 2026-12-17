<script setup lang="ts">
withDefaults(
  defineProps<{
    padded?: boolean
  }>(),
  {
    padded: true,
  }
)
</script>

<template>
  <div
    class="rounded-card border border-dn-border bg-dn-surface"
    :class="padded ? 'p-5' : ''"
  >
    <slot />
  </div>
</template>
