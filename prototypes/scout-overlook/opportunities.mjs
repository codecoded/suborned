import { evidence, identified, lookouts, reading } from './study.mjs';

const rounds = {
  id: 'rounds', label: 'The café round', area: 'terrace', mode: 'watch',
  prompt: 'The waitress keeps coming back to the doorway.', action: 'Watch her round',
};
const conversation = {
  id: 'conversation', label: 'Voices on the terrace', area: 'terrace', mode: 'listen',
  prompt: 'Another server is speaking from the café doorway.', action: 'Listen',
};

export const spots = {
  gallery: [
    { ...rounds, at: [.373, .472] },
    { ...conversation, at: [.411, .585] },
    { id: 'lift', at: [.492, .312], label: 'Glass lift landing', to: 'cafe' },
  ],
  cafe: [
    { ...rounds, at: [.266, .748] },
    { ...conversation, at: [.486, .554] },
    { id: 'lift', at: [.584, .313], label: 'To the Exchange balcony', to: 'gallery' },
  ],
  bay: [
    { id: 'official-car', at: [.596, .53], label: 'The official car', area: 'pickup', mode: 'watch',
      prompt: 'The driver waits by the official car.', action: 'Watch the pickup' },
    { id: 'driver-voices', at: [.468, .522], label: 'Voices by the car', area: 'pickup', mode: 'listen',
      prompt: 'The driver is talking about his shift.', action: 'Listen' },
  ],
};

export function available(state, data) {
  return spots[state.places[state.agent]].filter(spot =>
    !spot.mode || reading({ ...state, mode: spot.mode, area: spot.area }, data).kind);
}

export function routeLabel(spot) {
  return 'Ride to ' + lookouts[spot.to].site;
}

export function pulseReturns(state, data) {
  if (state.agent !== 'scout') return [];
  return available(state, data).filter(spot => spot.mode === 'listen').map(spot => spot.id);
}

export function guideStep(state, area) {
  if (state.tutorial === 'skipped' || state.tutorial === 'done') return '';
  if (state.agent !== 'scout') return 'Choose the Scout to follow this lead.';
  if (state.tutorial === 'new') return 'Pulse to pick up nearby voices, or inspect the street.';
  const seen = evidence(state, area).some(n => n.kind === 'watch');
  if (identified(state, area)) return area === 'terrace' ? 'Watch her round to learn where she goes.' : 'Watch the official car.';
  if (area === 'pickup') return seen ? 'Listen to the driver beside the car.' : 'Watch the official pickup.';
  if (evidence(state, area).some(n => n.kind === 'distant') && state.places.scout === 'gallery')
    return 'Take the glass lift to hear the quieter exchange.';
  if (!seen) return 'Watch the waitress on her round.';
  return state.places.scout === 'gallery' ? 'Pick out the voices on the terrace.' : 'Listen by the café doorway.';
}
