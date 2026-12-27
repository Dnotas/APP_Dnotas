import { describe, it, expect } from 'vitest';
import { ehImagem } from './tipoAnexo';

describe('ehImagem', () => {
  for (const ext of ['jpg', 'jpeg', 'png', 'gif', 'webp', 'JPG', 'PNG']) {
    it(`reconhece .${ext} como imagem`, () => {
      expect(ehImagem(`foto_123.${ext}`)).toBe(true);
    });
  }

  it('ignora query string na url (ex.: assinatura de link)', () => {
    expect(ehImagem('https://api.dnotas.com.br/uploads/chat/foto.png?v=2')).toBe(true);
  });

  for (const ext of ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'txt', 'm4a', 'mp3', 'webm']) {
    it(`nao reconhece .${ext} como imagem`, () => {
      expect(ehImagem(`arquivo.${ext}`)).toBe(false);
    });
  }

  it('nome sem extensao nao e imagem', () => {
    expect(ehImagem('semextensao')).toBe(false);
  });
});
