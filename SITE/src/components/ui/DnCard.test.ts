import { describe, it, expect } from 'vitest';
import { mount } from '@vue/test-utils';
import DnCard from './DnCard.vue';

describe('DnCard', () => {
  it('renderiza o conteúdo do slot default', () => {
    const wrapper = mount(DnCard, { slots: { default: '<p>Conteúdo do card</p>' } });
    expect(wrapper.text()).toContain('Conteúdo do card');
  });

  it('aplica padding por padrão (padded true)', () => {
    const wrapper = mount(DnCard, { slots: { default: 'Conteúdo' } });
    expect(wrapper.classes().some((c) => c.startsWith('p-'))).toBe(true);
  });

  it('não aplica padding quando padded é false', () => {
    const wrapper = mount(DnCard, { props: { padded: false }, slots: { default: 'Conteúdo' } });
    expect(wrapper.classes().some((c) => c.startsWith('p-'))).toBe(false);
  });
});
