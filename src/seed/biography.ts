import type { Payload } from 'payload'

/*
 * First content of the biography page (/<locale>/about), from the owner's profile text (English) + French.
 * Added only when the biography is still empty; afterwards it's edited in the back office → Biography.
 * In texts: a blank line starts a new paragraph; in item texts, lines starting with "- " are bullets.
 */
const L = (en: string, fr: string) => [{ locale: 'en', value: en }, { locale: 'fr', value: fr }]
const item = (title: [string, string], meta: [string, string] = ['', ''], text: [string, string] = ['', '']) => ({ title: L(...title), meta: L(...meta), text: L(...text) })
const chip = (en: string, fr: string = en) => item([en, fr])

export const BIOGRAPHY = {
  enabled: true,
  name: 'AVIT BURUNDI',
  fullName: 'Avit Igirubuntu',
  headline: L('Digital business professional · Affiliate management · Crypto & digital finance', 'Professionnel du business digital · Gestion d’affiliation · Crypto & finance numérique'),
  intro: L(
    'I am a digital business professional with experience in Affiliate Marketing, Affiliate Management, Player Acquisition, Partner Acquisition, Cryptocurrency and Digital Finance.',
    'Je suis un professionnel du business digital, avec une expérience en marketing d’affiliation, gestion d’affiliation, acquisition de joueurs, acquisition de partenaires, cryptomonnaies et finance numérique.',
  ),
  facts: [
    { label: L('Born', 'Naissance'), value: L('1 June 2002', '1er juin 2002') },
    { label: L('Country', 'Pays'), value: L('Burundi', 'Burundi') },
    { label: L('Province', 'Province'), value: L('Rumonge', 'Rumonge') },
    { label: L('Commune', 'Commune'), value: L('Burambi', 'Burambi') },
    { label: L('Home area', 'Colline natale'), value: L('Murago', 'Murago') },
  ],
  sections: [
    {
      slug: 'story', layout: 'text', visible: true, title: L('My story', 'Mon histoire'),
      body: L(
        'My name is Avit Igirubuntu, professionally known as AVIT BURUNDI. I was born on 1 June 2002 in Murago, Burambi Commune, Rumonge Province, Burundi.\n\nI am passionate about technology, online business, digital innovation and building professional networks.\n\nMy journey is built on determination, continuous learning, hard work and the ambition to create opportunities across Africa and internationally.',
        'Je m’appelle Avit Igirubuntu, connu professionnellement sous le nom d’AVIT BURUNDI. Je suis né le 1er juin 2002 à Murago, commune de Burambi, province de Rumonge, au Burundi.\n\nJe suis passionné par la technologie, le business en ligne, l’innovation numérique et la construction de réseaux professionnels.\n\nMon parcours repose sur la détermination, l’apprentissage continu, le travail acharné et l’ambition de créer des opportunités en Afrique et à l’international.',
      ),
      items: [],
    },
    {
      slug: 'family', layout: 'list', visible: true, title: L('Family background', 'Famille'), body: L('', ''),
      items: [item(['Father', 'Père'], ['Nsabimana Juvenal', 'Nsabimana Juvenal']), item(['Mother', 'Mère'], ['Ndayisenga Gertrude', 'Ndayisenga Gertrude'])],
    },
    {
      slug: 'education', layout: 'timeline', visible: true, title: L('Education', 'Formation'),
      body: L(
        'My educational journey began in Murago, Burundi. Moving from Murago to Rumonge to pursue my education was not easy. However, I remained determined and continued working towards my ambitions.',
        'Mon parcours scolaire a commencé à Murago, au Burundi. Quitter Murago pour Rumonge afin de poursuivre mes études n’a pas été facile. Mais je suis resté déterminé et j’ai continué à avancer vers mes ambitions.',
      ),
      items: [
        item(['Primary school', 'École primaire'], ['ÉCOFO Murago', 'ÉCOFO Murago']),
        item(['7th and 8th grade', '7e et 8e année'], ['Lycée Saint J. Baptiste de Murago', 'Lycée Saint J. Baptiste de Murago']),
        item(['9th grade', '9e année'], ['ÉCOFO Mu Rweji, Rumonge', 'ÉCOFO Mu Rweji, Rumonge']),
        item(['1ère IT', '1ère IT'], ['ESTRU, Rumonge', 'ESTRU, Rumonge'], ['Informatique de Télécommunication (IT)', 'Informatique de Télécommunication (IT)']),
        item(['2ème IT', '2ème IT'], ['ESTRU, Rumonge', 'ESTRU, Rumonge']),
        item(['3ème IT', '3ème IT'], ['Bujumbura', 'Bujumbura'], ['Diploma obtained', 'Diplôme obtenu']),
      ],
    },
    {
      slug: 'experience', layout: 'cards', visible: true, title: L('Professional experience', 'Expérience professionnelle'), body: L('', ''),
      items: [
        item(['1XBET — Affiliate Partner', '1XBET — Partenaire affilié'], ['Since 2022', 'Depuis 2022'], [
          'I started working with 1XBET in 2022 as an Affiliate Partner while I was still a student. My studies required much of my time, but I kept developing my knowledge and experience in affiliate marketing.\n- Affiliate marketing\n- Partner acquisition\n- Player acquisition\n- Building affiliate networks\n- Player support\n- Promotional coupon distribution\n- Online marketing and business development',
          'J’ai commencé à travailler avec 1XBET en 2022 comme partenaire affilié, alors que j’étais encore étudiant. Mes études me prenaient beaucoup de temps, mais j’ai continué à développer mes connaissances et mon expérience du marketing d’affiliation.\n- Marketing d’affiliation\n- Acquisition de partenaires\n- Acquisition de joueurs\n- Développement de réseaux d’affiliés\n- Assistance aux joueurs\n- Distribution de coupons promotionnels\n- Marketing en ligne et développement commercial',
        ]),
        item(['888STARZ — Affiliate Management', '888STARZ — Gestion d’affiliation'], ['', ''], [
          'I have also gained experience in affiliate management with 888STARZ.\n- Recruiting new affiliate partners\n- Supporting and managing partners\n- Developing affiliate networks\n- Expanding business activities\n- Building professional relationships in African markets',
          'J’ai aussi acquis une expérience en gestion d’affiliation avec 888STARZ.\n- Recrutement de nouveaux partenaires affiliés\n- Accompagnement et gestion des partenaires\n- Développement de réseaux d’affiliés\n- Expansion des activités\n- Relations professionnelles sur les marchés africains',
        ]),
      ],
    },
    {
      slug: 'activities', layout: 'cards', visible: true, title: L('What I do today', 'Mes activités actuelles'), body: L('', ''),
      items: [
        item(['Affiliate marketing & partner management', 'Marketing d’affiliation & gestion de partenaires'], ['', ''], [
          'Developing affiliate networks, recruiting partners, supporting existing partners and creating opportunities for business growth.',
          'Développer des réseaux d’affiliés, recruter des partenaires, accompagner les partenaires existants et créer des opportunités de croissance.',
        ]),
        item(['1XBET player support & coupon services', 'Assistance aux joueurs 1XBET & coupons'], ['', ''], [
          'Providing assistance to 1XBET players, distributing promotional coupons and helping users understand the platform and its services.',
          'Aider les joueurs 1XBET, distribuer des coupons promotionnels et accompagner les utilisateurs dans la découverte de la plateforme et de ses services.',
        ]),
        item(['Cryptocurrency & digital finance', 'Cryptomonnaies & finance numérique'], ['', ''], [
          'Cryptocurrency is one of my strongest areas of knowledge and professional interest.\n- Cryptocurrency\n- Blockchain technology\n- Digital assets\n- Cryptocurrency platforms\n- Digital financial systems\n- The cryptocurrency ecosystem',
          'Les cryptomonnaies sont l’un de mes plus grands domaines de compétence et d’intérêt professionnel.\n- Cryptomonnaies\n- Technologie blockchain\n- Actifs numériques\n- Plateformes de cryptomonnaies\n- Systèmes financiers numériques\n- L’écosystème des cryptomonnaies',
        ]),
      ],
    },
    {
      slug: 'skills', layout: 'chips', visible: true, title: L('Professional skills', 'Compétences professionnelles'), body: L('', ''),
      items: [
        chip('Affiliate Marketing', 'Marketing d’affiliation'), chip('Affiliate Management', 'Gestion d’affiliation'), chip('Partner Acquisition', 'Acquisition de partenaires'),
        chip('Player Acquisition', 'Acquisition de joueurs'), chip('Player Support', 'Assistance aux joueurs'), chip('Coupon Distribution', 'Distribution de coupons'),
        chip('Cryptocurrency', 'Cryptomonnaies'), chip('Blockchain', 'Blockchain'), chip('Digital Finance', 'Finance numérique'), chip('Business Development', 'Développement commercial'),
        chip('Online Marketing', 'Marketing en ligne'), chip('Social Media Marketing', 'Marketing sur les réseaux sociaux'), chip('Team Building', 'Constitution d’équipes'),
        chip('Digital Business Operations', 'Opérations de business digital'), chip('Partner Relationship Management', 'Gestion de la relation partenaires'),
      ],
    },
    {
      slug: 'markets', layout: 'chips', visible: true, title: L('African markets', 'Marchés africains'),
      body: L(
        'My professional activities and business connections include these countries. My ambition is to expand my network across all African countries and internationally.',
        'Mes activités professionnelles et mes relations d’affaires couvrent ces pays. Mon ambition est d’étendre mon réseau à tous les pays africains et à l’international.',
      ),
      items: [chip('Burundi'), chip('Rwanda'), chip('Congo'), chip('Tanzania', 'Tanzanie'), chip('Zambia', 'Zambie')],
    },
    {
      slug: 'achievements', layout: 'text', visible: true, title: L('Achievements', 'Réalisations'),
      body: L(
        'Throughout my journey, I have worked to build a network of players and affiliate partners.\n\nI have gained experience in recruiting partners, acquiring players, promoting digital platforms and developing affiliate networks.\n\nI remain focused on expanding my activities and creating stronger international business relationships.',
        'Tout au long de mon parcours, j’ai bâti un réseau de joueurs et de partenaires affiliés.\n\nJ’ai acquis de l’expérience dans le recrutement de partenaires, l’acquisition de joueurs, la promotion de plateformes digitales et le développement de réseaux d’affiliés.\n\nJe reste concentré sur l’expansion de mes activités et sur des relations d’affaires internationales plus solides.',
      ),
      items: [],
    },
    {
      slug: 'vision', layout: 'text', visible: true, title: L('My vision', 'Ma vision'),
      body: L(
        'My vision is to become a recognized professional in affiliate management, business development and the digital business industry in Africa.',
        'Ma vision est de devenir un professionnel reconnu de la gestion d’affiliation, du développement commercial et du business digital en Afrique.',
      ),
      items: [
        chip('Build a large affiliate network across Africa', 'Bâtir un grand réseau d’affiliés à travers l’Afrique'),
        chip('Establish international business partnerships', 'Nouer des partenariats d’affaires internationaux'),
        chip('Expand into new markets', 'Me développer sur de nouveaux marchés'),
        chip('Develop strong professional teams', 'Constituer des équipes professionnelles solides'),
        chip('Share knowledge and help others discover digital business opportunities', 'Partager mes connaissances et aider d’autres personnes à découvrir les opportunités du business digital'),
        chip('Establish AVIT BURUNDI as a recognized international professional brand', 'Faire d’AVIT BURUNDI une marque professionnelle reconnue à l’international'),
      ],
    },
    {
      slug: 'philosophy', layout: 'quotes', visible: true, title: L('My life philosophy', 'Ma philosophie'),
      body: L('I believe in courage, determination, consistency and continuous learning.', 'Je crois au courage, à la détermination, à la constance et à l’apprentissage continu.'),
      items: [
        chip('Fear does not stop death; it stops life.', 'La peur n’empêche pas la mort ; elle empêche la vie.'),
        chip('Never give up.', 'Ne jamais abandonner.'),
        chip('What you want to achieve today may be behind the step you are afraid to take today.', 'Ce que tu veux accomplir aujourd’hui se trouve peut-être derrière le pas que tu as peur de faire aujourd’hui.'),
      ],
    },
    { slug: 'gallery', layout: 'gallery', visible: true, title: L('Gallery', 'Galerie'), body: L('', ''), items: [] },
    { slug: 'contact', layout: 'contact', visible: true, title: L('Contact me', 'Me contacter'), body: L('', ''), items: [] },
  ],
  contacts: [
    { kind: 'email', label: 'Email', value: 'avitburundi@gmail.com' },
    { kind: 'telegram', label: 'Telegram', value: '@avitburundi' },
    { kind: 'phone', label: 'Lumitel Burundi', value: '+257 68 709 155' },
    { kind: 'phone', label: 'Onamob Burundi', value: '+257 77 709 155' },
    { kind: 'phone', label: 'MTN Rwanda', value: '+250 799 482 841' },
  ],
}

export async function seedBiography(payload: Payload, log: (m: string) => void) {
  const bio = await payload.findGlobal({ slug: 'biography', depth: 0 })
  if (bio.name || (bio.sections && bio.sections.length)) return   // already written / edited: never overwritten
  await payload.updateGlobal({ slug: 'biography', data: BIOGRAPHY as never, overrideAccess: true })
  log('biography')
}
