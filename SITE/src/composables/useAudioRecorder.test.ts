import { describe, it, expect } from 'vitest';
import { useAudioRecorder } from './useAudioRecorder';

describe('useAudioRecorder', () => {
  it('para sozinho depois do teto de duração configurado', async () => {
    const gravadorFalso = { start: () => {}, stop: () => {}, ondataavailable: null as any, state: 'inactive' };
    const { gravando, iniciar } = useAudioRecorder({ duracaoMaximaMs: 10, criarGravador: () => gravadorFalso as any });
    await iniciar();
    expect(gravando.value).toBe(true);
    await new Promise((r) => setTimeout(r, 30));
    expect(gravando.value).toBe(false);
  });
});
