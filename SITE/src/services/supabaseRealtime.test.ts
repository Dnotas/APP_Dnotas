import { describe, it, expect } from 'vitest';
import { criarClienteRealtime } from './supabaseRealtime';

function roleDoJwt(jwt: string): string {
  const payload = JSON.parse(atob(jwt.split('.')[1]));
  return payload.role;
}

describe('criarClienteRealtime', () => {
  it('usa a chave anon, nunca a service_role', () => {
    const cliente = criarClienteRealtime();
    // @ts-expect-error acesso a detalhe interno só pra garantir no teste que a key usada é a anon
    const key = cliente.supabaseKey as string;
    expect(roleDoJwt(key)).toBe('anon');
  });
});
