/*
 * The Terms and agreements of the app: what a new member agrees to when they create an account (sign-up, and Settings →
 * Terms and agreements). TalkBie is a chat app for everyone: nothing about football or betting belongs here
 * (apps/mobile/test/unit/for_everyone_test.dart). They say only what the app does, and agree with the privacy policy
 * (apps/web/src/legal/privacy.ts): change both together.
 *
 * After a change here: move the words of before to terms-old.ts, so that databases which hold them unchanged follow, or
 * run `pnpm seed --force-terms`. The team can also edit them in the back office → Terms and agreements.
 */
import { OLD_RULE_TITLES, TERMS_1 } from './terms-old'

type Term = { icon: string; en: string[]; fr: string[] }

export const TERMS: Term[] = [
  {
    icon: 'shield',
    en: ['Our agreement', 'These terms are an agreement between you and the team that runs TalkBie, named in our Privacy policy. By creating an account or using the app, you accept them. If you do not agree, please do not use TalkBie.'],
    fr: ['Notre accord', 'Ces conditions sont un accord entre vous et l’équipe qui exploite TalkBie, nommée dans notre Politique de confidentialité. En créant un compte ou en utilisant l’application, vous les acceptez. Si vous n’êtes pas d’accord, merci de ne pas utiliser TalkBie.'],
  },
  {
    icon: 'heart',
    en: ['Who can use TalkBie', 'You must be at least 13 years old. If the law of your country asks for more, or for the consent of a parent, that applies too. If we removed your account for breaking these terms, you may not open another one without our agreement.'],
    fr: ['Qui peut utiliser TalkBie', 'Vous devez avoir au moins 13 ans. Si la loi de votre pays demande un âge plus élevé, ou l’accord d’un parent, elle s’applique aussi. Si nous avons supprimé votre compte parce que vous n’avez pas respecté ces conditions, vous ne pouvez pas en ouvrir un autre sans notre accord.'],
  },
  {
    icon: 'shield',
    en: ['Your account', 'Use an email address that is yours. Never give your sign-in codes or your passwords to anyone: our team will never ask you for them. You are responsible for what is done with your account. If you think someone else is using it, sign them out in Settings and tell us.'],
    fr: ['Votre compte', 'Utilisez une adresse e-mail qui est à vous. Ne donnez jamais vos codes de connexion ni vos mots de passe : notre équipe ne vous les demandera jamais. Vous êtes responsable de ce qui est fait avec votre compte. Si vous pensez que quelqu’un d’autre l’utilise, déconnectez cette personne dans les Paramètres et prévenez-nous.'],
  },
  {
    icon: 'heart',
    en: ['What you send stays yours', 'Your messages, photos, videos, voice messages and stories belong to you. You only allow us to store them, copy them and deliver them to the people you send them to, so that the app can work. Send only what you have the right to share.'],
    fr: ['Ce que vous envoyez reste à vous', 'Vos messages, photos, vidéos, messages vocaux et stories vous appartiennent. Vous nous permettez seulement de les conserver, de les copier et de les remettre aux personnes à qui vous les envoyez, pour que l’application fonctionne. N’envoyez que ce que vous avez le droit de partager.'],
  },
  {
    icon: 'nolink',
    en: ['What is not allowed', [
      'You may not use TalkBie for:',
      '• threats, bullying, harassment or hate against anyone;',
      '• anything sexual that involves a person under 18. We remove it and may report it to the authorities;',
      '• sexual or violent content sent to people who did not ask for it;',
      '• encouraging violence, terrorism, suicide or self-harm;',
      '• scams, stolen accounts, or pretending to be someone else;',
      '• spam, mass messages and fake accounts;',
      '• selling or sharing anything illegal;',
      '• publishing other people’s private details, photos or conversations without their permission;',
      '• viruses, attacks, or programs that use the app in your place.',
    ].join('\n')],
    fr: ['Ce qui est interdit', [
      'Vous ne pouvez pas utiliser TalkBie pour :',
      '• menacer, intimider, harceler ou tenir des propos haineux contre qui que ce soit ;',
      '• tout contenu sexuel impliquant une personne de moins de 18 ans. Nous le supprimons et pouvons le signaler aux autorités ;',
      '• envoyer des contenus sexuels ou violents à des personnes qui ne les ont pas demandés ;',
      '• encourager la violence, le terrorisme, le suicide ou l’automutilation ;',
      '• les arnaques, les comptes volés ou l’usurpation d’identité ;',
      '• le spam, les envois en masse et les faux comptes ;',
      '• vendre ou partager ce qui est illégal ;',
      '• publier les informations, les photos ou les conversations privées d’autres personnes sans leur permission ;',
      '• les virus, les attaques, ou les programmes qui utilisent l’application à votre place.',
    ].join('\n')],
  },
  {
    icon: 'shield',
    en: ['Reporting and blocking', 'We do not tolerate abusive content or abusive people. Hold a message and choose Report to send it to our team, also in an encrypted chat. You can block anyone in a private chat, and leave any group.'],
    fr: ['Signaler et bloquer', 'Nous ne tolérons ni les contenus abusifs ni les personnes abusives. Appuyez longuement sur un message et choisissez Signaler pour l’envoyer à notre équipe, même dans une discussion chiffrée. Vous pouvez bloquer une personne dans une discussion privée, et quitter n’importe quel groupe.'],
  },
  {
    icon: 'shield',
    en: ['What we can do', 'If someone breaks these terms, we can remove what they posted, stop them from writing, close a group or remove their account. In serious cases we do it at once and may inform the authorities. If you think we made a mistake, write to the address in our Privacy policy and we will look at it again.'],
    fr: ['Ce que nous pouvons faire', 'Si une personne ne respecte pas ces conditions, nous pouvons supprimer ce qu’elle a publié, l’empêcher d’écrire, fermer un groupe ou supprimer son compte. Dans les cas graves, nous le faisons aussitôt et pouvons prévenir les autorités. Si vous pensez que nous nous sommes trompés, écrivez à l’adresse indiquée dans notre Politique de confidentialité et nous regarderons de nouveau.'],
  },
  {
    icon: 'shield',
    en: ['Privacy and encryption', 'Chats marked with a lock are end-to-end encrypted: only the people in the chat can read them. We cannot read them, and we cannot bring them back if you lose your phone or the password of your backup. In the other chats, our team can read messages when needed, to help you or to handle a report. The Privacy policy explains what we keep and why.'],
    fr: ['Vie privée et chiffrement', 'Les discussions marquées d’un cadenas sont chiffrées de bout en bout : seules les personnes de la discussion peuvent les lire. Nous ne pouvons pas les lire, ni les récupérer si vous perdez votre téléphone ou le mot de passe de votre sauvegarde. Dans les autres discussions, notre équipe peut lire les messages si c’est nécessaire, pour vous aider ou traiter un signalement. La Politique de confidentialité explique ce que nous conservons et pourquoi.'],
  },
  {
    icon: 'heart',
    en: ['Groups and channels', 'The person who creates a group or a channel, and its admins, decide who joins, who can write and what its own rules are. They must keep it within these terms. What people see in a group can be copied or shared by its members: think before you post.'],
    fr: ['Groupes et canaux', 'La personne qui crée un groupe ou un canal, et ses admins, décident qui le rejoint, qui peut écrire et quelles sont ses règles. Ils doivent veiller au respect de ces conditions. Ce qui est publié dans un groupe peut être copié ou partagé par ses membres : réfléchissez avant de publier.'],
  },
  {
    icon: 'clock',
    en: ['Calls', 'TalkBie cannot call emergency services: use your phone’s own calls for the police, an ambulance or the fire service. Do not record a call or share someone’s picture or voice without their permission.'],
    fr: ['Appels', 'TalkBie ne permet pas d’appeler les secours : utilisez les appels de votre téléphone pour joindre la police, une ambulance ou les pompiers. N’enregistrez pas un appel et ne partagez pas l’image ou la voix d’une personne sans sa permission.'],
  },
  {
    icon: 'nolink',
    en: ['Links and other services', 'Some parts of the app, such as maps, translation or the pages behind links, come from other companies, with their own terms. We do not check the links people send: open only those you trust. Automatic translations and voice messages shown as text can contain mistakes.'],
    fr: ['Liens et autres services', 'Certaines parties de l’application, comme les cartes, la traduction ou les pages derrière les liens, viennent d’autres entreprises, avec leurs propres conditions. Nous ne vérifions pas les liens que les gens envoient : n’ouvrez que ceux en qui vous avez confiance. Les traductions automatiques et les messages vocaux affichés en texte peuvent contenir des erreurs.'],
  },
  {
    icon: 'tag',
    en: ['Cost', 'TalkBie is free. Your mobile operator may charge you for the internet data the app uses, above all for calls, videos and photos.'],
    fr: ['Coût', 'TalkBie est gratuit. Votre opérateur peut vous facturer les données internet utilisées par l’application, surtout pour les appels, les vidéos et les photos.'],
  },
  {
    icon: 'shield',
    en: ['Our responsibility', 'We work to keep TalkBie safe and running, but we offer it as it is: it can stop, change, or lose a message. Keep a copy of what matters to you. As far as the law allows, we are not responsible for what people write or do on TalkBie, or for losses that come from using it or from not being able to use it. Nothing here takes away the rights the law gives you.'],
    fr: ['Notre responsabilité', 'Nous travaillons pour que TalkBie reste sûr et disponible, mais nous le proposons tel quel : il peut s’arrêter, changer ou perdre un message. Gardez une copie de ce qui compte pour vous. Dans la mesure permise par la loi, nous ne sommes pas responsables de ce que les gens écrivent ou font sur TalkBie, ni des pertes liées à son utilisation ou à l’impossibilité de l’utiliser. Rien ici ne vous retire les droits que la loi vous donne.'],
  },
  {
    icon: 'tag',
    en: ['The TalkBie name and app', 'The app, its name, its logo and its design belong to the team that runs TalkBie. You may use the app for yourself and your groups. You may not copy it, sell it or present another app as TalkBie.'],
    fr: ['Le nom et l’application TalkBie', 'L’application, son nom, son logo et son apparence appartiennent à l’équipe qui exploite TalkBie. Vous pouvez utiliser l’application pour vous et vos groupes. Vous ne pouvez pas la copier, la vendre ou présenter une autre application comme étant TalkBie.'],
  },
  {
    icon: 'clock',
    en: ['Leaving TalkBie', 'You can delete your account at any time in Settings → Delete account. It is done at once and cannot be undone. Messages you sent to other people stay in their chats, without your name or photo.'],
    fr: ['Quitter TalkBie', 'Vous pouvez supprimer votre compte à tout moment dans Paramètres → Supprimer le compte. C’est fait aussitôt et c’est définitif. Les messages que vous avez envoyés à d’autres personnes restent dans leurs discussions, sans votre nom ni votre photo.'],
  },
  {
    icon: 'clock',
    en: ['Changes, law and contact', 'We may change these terms. The current ones are always in Settings, and we tell you in the app before an important change applies. The law of the country where the team that runs TalkBie is based applies, and you keep the protection of the law where you live. Questions: Settings → Help.'],
    fr: ['Modifications, loi et contact', 'Nous pouvons modifier ces conditions. Celles en vigueur sont toujours dans les Paramètres, et nous vous prévenons dans l’application avant qu’un changement important s’applique. La loi du pays où est établie l’équipe qui exploite TalkBie s’applique, et vous gardez la protection de la loi du lieu où vous vivez. Questions : Paramètres → Aide.'],
  },
]

type Text = { locale?: string | null; value?: string | null }[] | null | undefined
const say = (t: unknown, locale: string) => (Array.isArray(t) ? ((t as NonNullable<Text>).find((x) => x.locale === locale)?.value ?? '') : '').trim()

/** The terms as the database keeps them. */
export const termsRows = () =>
  TERMS.map((r) => ({
    icon: r.icon as 'shield',
    title: [{ locale: 'en', value: r.en[0] }, { locale: 'fr', value: r.fr[0] }],
    body: [{ locale: 'en', value: r.en[1] }, { locale: 'fr', value: r.fr[1] }],
  }))

/** Are these terms an earlier version's, untouched by the team? */
export function isOldTerms(rules: { title?: unknown; body?: unknown }[] | null | undefined): boolean {
  if (!rules?.length) return false
  if (OLD_RULE_TITLES.some((titles) => titles.length === rules.length && titles.every((t, i) => say(rules[i].title, 'en') === t))) return true
  return TERMS_1.length === rules.length && TERMS_1.every((t, i) =>
    say(rules[i].title, 'en') === t.en[0] && say(rules[i].body, 'en') === t.en[1] && say(rules[i].title, 'fr') === t.fr[0] && say(rules[i].body, 'fr') === t.fr[1])
}
