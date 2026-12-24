function getSecureRandomInt(max: number): number {
  if (max <= 1) {
    return 0;
  }

  // Rejection sampling over Uint32 range eliminates modulo bias.
  const uint32Range = 0x100000000;
  const limit = uint32Range - (uint32Range % max);
  const buffer = new Uint32Array(1);
  let value: number;

  do {
    globalThis.crypto.getRandomValues(buffer);
    value = buffer[0];
  } while (value >= limit);

  return value % max;
}

export function createToken({
  withUppercase = true,
  withLowercase = true,
  withNumbers = true,
  withSymbols = false,
  length = 64,
  alphabet,
}: {
  withUppercase?: boolean
  withLowercase?: boolean
  withNumbers?: boolean
  withSymbols?: boolean
  length?: number
  alphabet?: string
}) {
  const allAlphabet = alphabet ?? [
    withUppercase ? 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' : '',
    withLowercase ? 'abcdefghijklmnopqrstuvwxyz' : '',
    withNumbers ? '0123456789' : '',
    withSymbols ? '.,;:!?/-"\'#{([|\\@)]=}*+' : '',
  ].join('');

  if (allAlphabet.length === 0 || length <= 0) {
    return '';
  }

  return Array.from({ length }, () => allAlphabet[getSecureRandomInt(allAlphabet.length)]).join('');
}
