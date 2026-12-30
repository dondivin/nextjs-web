import type { LegalDoc } from './types'

/*
 * "Delete your account" for people who no longer have the app: Google Play asks for its address in the Data safety form.
 * What goes and what stays: apps/api/src/chat/forget.ts and deleteMemberAccount (back office → Members → Delete).
 */
const en: LegalDoc = {
  title: 'Delete your {app} account',
  description: 'How to delete your {app} account and its data, in the app or by email.',
  updated: 'Last updated: {date}',
  short: null,
  contents: null,
  sections: [
    {
      id: 'app', title: 'In the app',
      blocks: [
        { p: 'The quickest way. It is done at once and cannot be undone.' },
        { steps: ['Open {app} and go to **Settings**.', 'At the bottom, tap **Delete account**.', 'Type DELETE and tap **Delete my account**.'] },
      ],
    },
    {
      id: 'email', title: 'Without the app',
      blocks: [
        { p: '{deleteContact}' },
        { p: '{deleteMore}' },
      ],
    },
    {
      id: 'gone', title: 'What is deleted',
      blocks: [
        { list: [
          'Your account: email, name, username, photo, what you wrote about yourself, settings and passwords.',
          'Your devices, notification addresses, encryption keys and encrypted chat backup.',
          'Your stories, stickers, private calls, chat requests and read receipts.',
          'Your place in groups. A group you own passes to one of its admins or members.',
        ] },
      ],
    },
    {
      id: 'stays', title: 'What stays',
      blocks: [
        { list: [
          '**Messages, photos and files you sent**, because they are part of other people’s chats. They are shown as “Deleted account”, without your name or photo. We delete them, and your help chat with our team, if you ask us by email. Copies that people have on their phones stay there.',
          '**Your help chat with our team**, and **reports** about messages, to keep people safe and handle disputes.',
          '**Safety copies of our database**, for a limited time, until newer copies replace them.',
        ] },
        { p: 'More in our [privacy policy]({privacyUrl}).' },
      ],
    },
  ],
}

const fr: LegalDoc = {
  title: 'Supprimer votre compte {app}',
  description: 'Comment supprimer votre compte {app} et ses données, dans l’application ou par e-mail.',
  updated: 'Dernière mise à jour : {date}',
  short: null,
  contents: null,
  sections: [
    {
      id: 'app', title: 'Dans l’application',
      blocks: [
        { p: 'Le plus rapide. C’est fait aussitôt et c’est définitif.' },
        { steps: ['Ouvrez {app} et allez dans **Paramètres**.', 'Tout en bas, touchez **Supprimer le compte**.', 'Écrivez DELETE et touchez **Supprimer mon compte**.'] },
      ],
    },
    {
      id: 'email', title: 'Sans l’application',
      blocks: [
        { p: '{deleteContact}' },
        { p: '{deleteMore}' },
      ],
    },
    {
      id: 'gone', title: 'Ce qui est supprimé',
      blocks: [
        { list: [
          'Votre compte : e-mail, nom, nom d’utilisateur, photo, ce que vous avez écrit sur vous, réglages et mots de passe.',
          'Vos appareils, adresses de notification, clés de chiffrement et sauvegarde chiffrée des discussions.',
          'Vos stories, autocollants, appels privés, demandes de discussion et accusés de lecture.',
          'Votre place dans les groupes. Un groupe qui vous appartient passe à l’un de ses admins ou membres.',
        ] },
      ],
    },
    {
      id: 'stays', title: 'Ce qui reste',
      blocks: [
        { list: [
          '**Les messages, photos et fichiers que vous avez envoyés**, car ils font partie des discussions d’autres personnes. Ils s’affichent comme « Compte supprimé », sans votre nom ni votre photo. Nous les supprimons, ainsi que votre discussion d’aide avec notre équipe, si vous nous le demandez par e-mail. Les copies que des personnes ont sur leur téléphone y restent.',
          '**Votre discussion d’aide avec notre équipe** et **les signalements** de messages, pour protéger les personnes et régler les litiges.',
          '**Les copies de sécurité de notre base de données**, pendant un temps limité, jusqu’à ce que des copies plus récentes les remplacent.',
        ] },
        { p: 'Plus de détails dans notre [politique de confidentialité]({privacyUrl}).' },
      ],
    },
  ],
}

export const deleteAccount: Record<string, LegalDoc> = { en, fr }
