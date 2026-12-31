import type { LegalDoc } from './types'

/*
 * The privacy policy. It describes what the code does: when the app or the server starts to collect, send or keep
 * something else, change it here (both languages), move UPDATED, and check docs/STORE-FORMS.md too.
 */
export const UPDATED = '2026-12-31'

const en: LegalDoc = {
  title: 'Privacy policy',
  description: 'What {app} collects, why, who can see it, how long it is kept and how to have it deleted.',
  updated: 'Last updated: {date}',
  short: {
    title: 'In short',
    lines: [
      'We use your data to run the chat. There are no ads in {app}, no advertising trackers, and we do not sell your data.',
      'Chats marked with a **lock** are end-to-end encrypted: only the people in them can read them. Our team can read the others when needed.',
      'We never read your phone’s address book. Your location is sent only when you choose to send it.',
      'You can delete your account at any time, [in the app or by email]({deleteUrl}).',
    ],
  },
  contents: 'On this page',
  sections: [
    {
      id: 'who', title: 'Who we are',
      blocks: [
        { p: '{app} is a chat app for everyone. It is run by {who}{address}. This policy covers the {app} app for Android and iPhone and this website.' },
        { p: 'Questions about your data: {contact}.' },
      ],
    },
    {
      id: 'collect', title: 'What we collect and why',
      blocks: [
        {
          table: {
            head: ['What', 'Details', 'Why'],
            rows: [
              ['Your account', 'Email address, name, username, and what you add yourself: photo and a few words about you.', 'To sign you in and to show people who they are talking to. Your email is not shown to other members.'],
              ['What you send', 'Messages, photos, videos, voice messages, documents, stories, reactions, polls, and a location or a contact you choose to share.', 'To deliver them to the people you send them to.'],
              ['Who and when', 'Your chats, groups and requests, when messages were sent and read, when you were last online, your calls (with whom, when, how long). We have this for encrypted chats too: not what is said, but between whom and when.', 'To deliver messages and calls, and to show ticks, “last seen” and your call list.'],
              ['Your devices', 'Name and type of the phone, app version, a device number made by the app, the address for notifications, public encryption keys, when it was last used.', 'To keep your account safe, encrypt your chats and send you notifications.'],
              ['Sign-in and safety', 'Sign-in codes and the two-step password (kept in a form we cannot read back), your password hint, reports, and what our team did about them.', 'To protect accounts and act against abuse.'],
              ['Your choices', 'Settings, muted and blocked people, folders, stickers you made.', 'So that the app works the way you set it, on a new phone too.'],
              ['Connection', 'The internet address (IP) of your phone or computer, which every server you reach sees. We do not store it in your account; technical logs may hold it for a short time.', 'To make the connection work and stop attacks.'],
            ],
          },
        },
        { p: 'You need an email address and a name to have an account. Everything else is up to you.' },
      ],
    },
    {
      id: 'read', title: 'Who can read your messages',
      blocks: [
        { p: '**Chats with a lock** (private chats between people who use the app, and groups created as encrypted): your phone encrypts messages, photos, voice messages and files before they leave it. Only the phones of the people in the chat can open them. We cannot, and neither can the companies we work with.' },
        { p: '**Everything else**: the lounge, channels, other groups, the help chat, private chats without a lock, and stories shown to everyone. The texts are stored encrypted with a key that our server holds; photos and files are stored without that extra encryption. Our team can read them, to help you, handle reports and remove what breaks the rules.' },
        { list: [
          '**Reports.** When someone reports a message from an encrypted chat, their phone sends us the text of that message.',
          '**Calls** are encrypted between the phones. We do not listen to them or record them.',
          '**Chat backup.** If you turn it on, your phone encrypts it with your backup password before sending it. We cannot open it, and we cannot recover it without that password.',
          '**Link previews.** When you type a link, our server opens the page to make its preview, also in an encrypted chat. So our server sees that address; the site does not see your phone.',
        ] },
      ],
    },
    {
      id: 'phone', title: 'What stays on your phone',
      blocks: [
        { list: [
          '**Your chats** are kept on your phone in an encrypted database, so that they open at once. The phone’s own backup (Google or Apple) may include that encrypted copy.',
          '**Face ID, fingerprint and screen lock**: the phone only tells the app yes or no.',
          '**Voice messages as text**: the phone writes them down itself. Neither the recording nor the text is sent for it.',
          '**Translations in private and encrypted chats** are done by the phone.',
          '**Your address book, call log and SMS**: the app never asks for them.',
        ] },
      ],
    },
    {
      id: 'permissions', title: 'Permissions the app asks for',
      blocks: [
        { p: 'Each one is asked when you first use the feature. You can refuse, or change your mind in the phone’s settings; the rest of the app still works.' },
        { list: [
          '**Camera**: photos, videos and video calls.',
          '**Microphone**: voice messages and calls.',
          '**Photos**: to send the ones you pick and to save ones you receive.',
          '**Location**: only on the page where you send a location, to show where you are on the map. A place is sent only when you tap Send. Never in the background.',
          '**Notifications**: new messages and calls.',
          '**Bluetooth**: to hear calls on your headset.',
          '**Speech recognition** (iPhone): voice messages as text, on the phone.',
          '**Screen sharing**: only during a call, when you start it. The people in the call see what is on your screen.',
        ] },
      ],
    },
    {
      id: 'share', title: 'Who else receives data',
      blocks: [
        { p: 'We do not sell your data or give it to anyone for advertising. These companies handle some of it so that {app} can work:' },
        { list: [
          '**Hosting and storage**: the company that hosts our server, **MongoDB Atlas** (database) and **Cloudflare** (protection of our servers and storage of files).',
          '**Email**: the company that delivers our emails receives your address and the email, such as a sign-in code.',
          '**Google (Firebase) and Apple** deliver notifications. They get an identifier of your app and the notification. For encrypted chats it only says that there is a new message. For the others it shows the text, unless you turn that off in Settings → Notifications.',
          '**Google Translate**: when you translate messages in a room without a lock, or turn on automatic translation there, Google gets the text and the language, not who wrote it or who asked. The translation is kept on our server for 30 days, encrypted. [How Google handles it](https://cloud.google.com/translate/data-usage).',
          '**Google ML Kit** translates on Android phones. The text stays on the phone; Google receives technical data: phone model, app version, languages used, speed, errors and an installation number. [What ML Kit collects](https://developers.google.com/ml-kit/android-data-disclosure).',
          '**KLIPY** (Kikliko, Inc., USA) provides the GIFs. Your phone gets them from KLIPY directly, so KLIPY sees your internet address, your type of device, what you search for and which GIFs are shown, but not your name or your chats. [KLIPY’s privacy policy](https://klipy.com/support/privacy-policy).',
          '**Maps**: the maps in chats come from a map service, OpenStreetMap unless the map itself names another. Your phone gets them from it directly, so it sees your internet address and which area is shown, but not your name, your chats or who sent the place. [OpenStreetMap’s privacy policy](https://osmfoundation.org/wiki/Privacy_Policy). For the name of a street, and when you search for a place, your phone asks its own service (Google or Apple). “Open in Maps” opens the place in your maps app.',
          '**Calls**: to connect two phones, the app asks a connection server, which may be Google’s, for your internet address. A call goes straight from phone to phone when it can, so the phones in it see each other’s internet address. Otherwise it passes through a relay server, still encrypted.',
        ] },
        { p: 'We may also give data to an authority when the law obliges us to, or when it is needed to protect someone from serious harm. We cannot give the content of encrypted chats: we do not have it.' },
        { p: 'Other members see your name, username, photo and what you wrote about yourself. You choose who sees when you were last online, whether read receipts are sent, who can write to you and who sees your stories.' },
      ],
    },
    {
      id: 'website', title: 'This website',
      blocks: [
        { p: 'The website has no ad trackers and no visitor statistics. It keeps one cookie for your language, and your browser remembers the bookmaker you picked. Our team’s sign-in uses a cookie as well. The logos of football teams load from API-Football (api-sports.io) and the fonts from Google: both see your internet address.' },
        { p: 'It has links to bookmakers, and we may earn a commission when you sign up with one. Their own privacy policies apply on their sites. The {app} app takes no bets.' },
      ],
    },
    {
      id: 'keep', title: 'How long we keep it',
      blocks: [
        {
          table: {
            head: ['What', 'How long', 'Good to know'],
            rows: [
              ['Account, settings, call list', 'Until you delete your account.', ''],
              ['Messages and files', 'Until they are deleted, or their group is. Our team can also set a time after which photos, voice messages, videos and documents are removed.', 'With disappearing messages, they are erased from our server when their time is up.'],
              ['Messages you delete for everyone', 'They disappear from the chat at once, but a copy stays on our server for safety and moderation, until you ask us to erase it.', 'We cannot read that copy if the chat was encrypted.'],
              ['Photos opened once', 'Erased once everyone has opened them, or after 14 days.', ''],
              ['Stories', '6 to 48 hours, as you choose. Then the story, its file and its list of viewers are erased.', ''],
              ['Encrypted chat backup', 'Until you delete it, a new one replaces it, or you delete your account.', ''],
              ['Translations in open rooms', '30 days.', ''],
              ['Link previews', 'One day on our server; the preview stays in the message.', ''],
              ['Sign-in codes', 'One day.', ''],
              ['Reports', 'As long as we need them to keep people safe.', 'They can stay after an account is deleted.'],
            ],
          },
        },
        { p: 'Safety copies of our database can hold deleted data for a limited time, until newer copies replace them.' },
      ],
    },
    {
      id: 'delete', title: 'Deleting your account',
      blocks: [
        { p: 'In the app: **Settings → Delete account**. It is done at once. Without the app: write to us. What is deleted and what stays is explained on [this page]({deleteUrl}).' },
      ],
    },
    {
      id: 'rights', title: 'Your rights',
      blocks: [
        { p: 'Wherever you live, you can ask us for a copy of your data, to correct it, to delete it, or to stop using it for a purpose you do not agree with. Most of it you can see, change or delete yourself in the app. For the rest: {contact}. We answer within 30 days, and we may ask you to write from the email of your account to be sure it is you.' },
        { p: 'We use your data to provide the service you signed up for, to keep it safe (our legitimate interest), to respect the law, and, for permissions and optional features, because you said yes. You can take that yes back at any time. You can also complain to the data protection authority of your country.' },
      ],
    },
    {
      id: 'children', title: 'Children',
      blocks: [
        { p: '{app} is not meant for children under 13, or under the age at which the law of your country lets you agree to this yourself. If you think a child has an account, tell us and we will delete it.' },
      ],
    },
    {
      id: 'security', title: 'Security and where your data is',
      blocks: [
        { p: 'Everything between your phone and our servers travels encrypted. Message texts are encrypted in our database, and access is limited to our team. No system is perfectly safe: if something serious happens to your data, we will tell you.' },
        { p: 'Our servers and the companies above may be in a country other than yours, including the United States. We only use companies that commit to protecting the data they handle for us.' },
      ],
    },
    {
      id: 'changes', title: 'Changes',
      blocks: [
        { p: 'When we change this policy, we change the date at the top. If the change is important, we also tell you in the app before it applies.' },
      ],
    },
    {
      id: 'contact', title: 'Contact',
      blocks: [{ p: '{whoStart}{address}. {contactLong}' }],
    },
  ],
}

const fr: LegalDoc = {
  title: 'Politique de confidentialité',
  description: 'Ce que {app} collecte, pourquoi, qui peut le voir, combien de temps c’est conservé et comment le faire supprimer.',
  updated: 'Dernière mise à jour : {date}',
  short: {
    title: 'En bref',
    lines: [
      'Nous utilisons vos données pour faire fonctionner la messagerie. Il n’y a ni publicité ni traceur publicitaire dans {app}, et nous ne vendons pas vos données.',
      'Les discussions marquées d’un **cadenas** sont chiffrées de bout en bout : seules les personnes qui y participent peuvent les lire. Notre équipe peut lire les autres si nécessaire.',
      'Nous ne lisons jamais le carnet d’adresses de votre téléphone. Votre position n’est envoyée que si vous décidez de l’envoyer.',
      'Vous pouvez supprimer votre compte à tout moment, [dans l’application ou par e-mail]({deleteUrl}).',
    ],
  },
  contents: 'Sur cette page',
  sections: [
    {
      id: 'who', title: 'Qui nous sommes',
      blocks: [
        { p: '{app} est une application de discussion pour tous. Elle est exploitée par {who}{address}. Cette politique concerne l’application {app} pour Android et iPhone, ainsi que ce site.' },
        { p: 'Questions sur vos données : {contact}.' },
      ],
    },
    {
      id: 'collect', title: 'Ce que nous collectons et pourquoi',
      blocks: [
        {
          table: {
            head: ['Quoi', 'Détails', 'Pourquoi'],
            rows: [
              ['Votre compte', 'Adresse e-mail, nom, nom d’utilisateur, et ce que vous ajoutez vous-même : photo et quelques mots sur vous.', 'Pour vous connecter et montrer aux gens à qui ils parlent. Votre e-mail n’est pas montré aux autres membres.'],
              ['Ce que vous envoyez', 'Messages, photos, vidéos, messages vocaux, documents, stories, réactions, sondages, et une position ou un contact que vous choisissez de partager.', 'Pour les remettre aux personnes à qui vous les envoyez.'],
              ['Avec qui et quand', 'Vos discussions, groupes et demandes, l’heure d’envoi et de lecture des messages, votre dernière connexion, vos appels (avec qui, quand, combien de temps). Nous l’avons aussi pour les discussions chiffrées : pas ce qui est dit, mais entre qui et quand.', 'Pour remettre les messages et les appels, et afficher les coches, « vu à » et votre liste d’appels.'],
              ['Vos appareils', 'Nom et type du téléphone, version de l’application, un numéro d’appareil créé par l’application, l’adresse pour les notifications, les clés publiques de chiffrement, la date de dernière utilisation.', 'Pour protéger votre compte, chiffrer vos discussions et vous envoyer des notifications.'],
              ['Connexion et sécurité', 'Codes de connexion et mot de passe en deux étapes (conservés sous une forme que nous ne pouvons pas relire), votre indice de mot de passe, les signalements et ce que notre équipe en a fait.', 'Pour protéger les comptes et agir contre les abus.'],
              ['Vos choix', 'Réglages, personnes masquées et bloquées, dossiers, autocollants que vous avez créés.', 'Pour que l’application fonctionne comme vous l’avez réglée, aussi sur un nouveau téléphone.'],
              ['Connexion internet', 'L’adresse internet (IP) de votre téléphone ou ordinateur, que voit tout serveur que vous contactez. Nous ne l’enregistrons pas dans votre compte ; des journaux techniques peuvent la garder peu de temps.', 'Pour que la connexion fonctionne et pour bloquer les attaques.'],
            ],
          },
        },
        { p: 'Il faut une adresse e-mail et un nom pour avoir un compte. Tout le reste dépend de vous.' },
      ],
    },
    {
      id: 'read', title: 'Qui peut lire vos messages',
      blocks: [
        { p: '**Discussions avec un cadenas** (discussions privées entre personnes qui utilisent l’application, et groupes créés comme chiffrés) : votre téléphone chiffre les messages, photos, messages vocaux et fichiers avant leur départ. Seuls les téléphones des personnes de la discussion peuvent les ouvrir. Nous ne le pouvons pas, et les entreprises avec qui nous travaillons non plus.' },
        { p: '**Tout le reste** : le salon, les canaux, les autres groupes, l’aide, les discussions privées sans cadenas et les stories visibles par tous. Les textes sont conservés chiffrés avec une clé que détient notre serveur ; les photos et fichiers sont conservés sans ce chiffrement supplémentaire. Notre équipe peut les lire, pour vous aider, traiter les signalements et retirer ce qui enfreint les règles.' },
        { list: [
          '**Signalements.** Quand quelqu’un signale un message d’une discussion chiffrée, son téléphone nous envoie le texte de ce message.',
          '**Les appels** sont chiffrés entre les téléphones. Nous ne les écoutons pas et ne les enregistrons pas.',
          '**Sauvegarde des discussions.** Si vous l’activez, votre téléphone la chiffre avec votre mot de passe de sauvegarde avant de l’envoyer. Nous ne pouvons ni l’ouvrir ni la récupérer sans ce mot de passe.',
          '**Aperçus de liens.** Quand vous écrivez un lien, notre serveur ouvre la page pour en faire l’aperçu, aussi dans une discussion chiffrée. Notre serveur voit donc cette adresse ; le site ne voit pas votre téléphone.',
        ] },
      ],
    },
    {
      id: 'phone', title: 'Ce qui reste sur votre téléphone',
      blocks: [
        { list: [
          '**Vos discussions** sont gardées sur votre téléphone dans une base de données chiffrée, pour s’ouvrir aussitôt. La sauvegarde du téléphone (Google ou Apple) peut contenir cette copie chiffrée.',
          '**Face ID, empreinte et verrouillage** : le téléphone répond seulement oui ou non à l’application.',
          '**Messages vocaux en texte** : le téléphone les transcrit lui-même. Ni l’enregistrement ni le texte ne sont envoyés pour cela.',
          '**Les traductions dans les discussions privées et chiffrées** sont faites par le téléphone.',
          '**Votre carnet d’adresses, votre journal d’appels et vos SMS** : l’application ne les demande jamais.',
        ] },
      ],
    },
    {
      id: 'permissions', title: 'Autorisations demandées',
      blocks: [
        { p: 'Chacune est demandée la première fois que vous utilisez la fonction. Vous pouvez refuser, ou changer d’avis dans les réglages du téléphone ; le reste de l’application fonctionne toujours.' },
        { list: [
          '**Appareil photo** : photos, vidéos et appels vidéo.',
          '**Microphone** : messages vocaux et appels.',
          '**Photos** : pour envoyer celles que vous choisissez et enregistrer celles que vous recevez.',
          '**Position** : seulement sur la page où vous envoyez un lieu, pour montrer sur la carte où vous êtes. Un lieu n’est envoyé que quand vous touchez Envoyer. Jamais en arrière-plan.',
          '**Notifications** : nouveaux messages et appels.',
          '**Bluetooth** : pour entendre les appels dans votre casque.',
          '**Reconnaissance vocale** (iPhone) : messages vocaux en texte, sur le téléphone.',
          '**Partage d’écran** : seulement pendant un appel, quand vous le lancez. Les personnes de l’appel voient ce qui est sur votre écran.',
        ] },
      ],
    },
    {
      id: 'share', title: 'Qui d’autre reçoit des données',
      blocks: [
        { p: 'Nous ne vendons pas vos données et ne les donnons à personne pour de la publicité. Ces entreprises en traitent une partie pour que {app} fonctionne :' },
        { list: [
          '**Hébergement et stockage** : l’entreprise qui héberge notre serveur, **MongoDB Atlas** (base de données) et **Cloudflare** (protection de nos serveurs et stockage des fichiers).',
          '**E-mail** : l’entreprise qui distribue nos e-mails reçoit votre adresse et l’e-mail, par exemple un code de connexion.',
          '**Google (Firebase) et Apple** remettent les notifications. Ils reçoivent un identifiant de votre application et la notification. Pour les discussions chiffrées, elle dit seulement qu’il y a un nouveau message. Pour les autres, elle montre le texte, sauf si vous le désactivez dans Paramètres → Notifications.',
          '**Google Traduction** : quand vous traduisez des messages dans un salon sans cadenas, ou y activez la traduction automatique, Google reçoit le texte et la langue, pas qui l’a écrit ni qui l’a demandé. La traduction est gardée 30 jours sur notre serveur, chiffrée. [Comment Google la traite](https://cloud.google.com/translate/data-usage).',
          '**Google ML Kit** traduit sur les téléphones Android. Le texte reste sur le téléphone ; Google reçoit des données techniques : modèle du téléphone, version de l’application, langues utilisées, vitesse, erreurs et un numéro d’installation. [Ce que ML Kit collecte](https://developers.google.com/ml-kit/android-data-disclosure).',
          '**KLIPY** (Kikliko, Inc., États-Unis) fournit les GIF. Votre téléphone les reçoit directement de KLIPY, qui voit donc votre adresse internet, votre type d’appareil, ce que vous cherchez et les GIF affichés, mais ni votre nom ni vos discussions. [Politique de confidentialité de KLIPY](https://klipy.com/support/privacy-policy).',
          '**Cartes** : les cartes des discussions viennent d’un service de cartes, OpenStreetMap sauf si la carte en nomme un autre. Votre téléphone les reçoit directement de ce service, qui voit donc votre adresse internet et la zone affichée, mais ni votre nom, ni vos discussions, ni qui a envoyé le lieu. [Politique de confidentialité d’OpenStreetMap](https://osmfoundation.org/wiki/Privacy_Policy). Pour le nom d’une rue, et quand vous cherchez un lieu, votre téléphone demande à son propre service (Google ou Apple). « Ouvrir dans Plans » ouvre le lieu dans votre application de cartes.',
          '**Appels** : pour relier deux téléphones, l’application demande votre adresse internet à un serveur de connexion, qui peut être celui de Google. Un appel va directement d’un téléphone à l’autre quand c’est possible : les téléphones de l’appel voient donc leurs adresses internet. Sinon, il passe par un serveur relais, toujours chiffré.',
        ] },
        { p: 'Nous pouvons aussi remettre des données à une autorité quand la loi nous y oblige, ou quand c’est nécessaire pour protéger quelqu’un d’un danger grave. Nous ne pouvons pas donner le contenu des discussions chiffrées : nous ne l’avons pas.' },
        { p: 'Les autres membres voient votre nom, votre nom d’utilisateur, votre photo et ce que vous avez écrit sur vous. Vous choisissez qui voit votre dernière connexion, si les accusés de lecture sont envoyés, qui peut vous écrire et qui voit vos stories.' },
      ],
    },
    {
      id: 'website', title: 'Ce site',
      blocks: [
        { p: 'Le site n’a ni traceur publicitaire ni statistiques de visite. Il garde un cookie pour votre langue, et votre navigateur retient le bookmaker que vous avez choisi. La connexion de notre équipe utilise aussi un cookie. Les logos des équipes de football viennent d’API-Football (api-sports.io) et les polices de Google : les deux voient votre adresse internet.' },
        { p: 'Il contient des liens vers des bookmakers, et nous pouvons toucher une commission si vous vous inscrivez chez l’un d’eux. Leurs propres politiques de confidentialité s’appliquent sur leurs sites. L’application {app} ne prend aucun pari.' },
      ],
    },
    {
      id: 'keep', title: 'Combien de temps nous les gardons',
      blocks: [
        {
          table: {
            head: ['Quoi', 'Durée', 'Bon à savoir'],
            rows: [
              ['Compte, réglages, liste d’appels', 'Jusqu’à la suppression de votre compte.', ''],
              ['Messages et fichiers', 'Jusqu’à leur suppression, ou celle de leur groupe. Notre équipe peut aussi fixer une durée après laquelle les photos, messages vocaux, vidéos et documents sont retirés.', 'Avec les messages éphémères, ils sont effacés de notre serveur à la fin de leur durée.'],
              ['Messages supprimés pour tout le monde', 'Ils disparaissent aussitôt de la discussion, mais une copie reste sur notre serveur pour la sécurité et la modération, jusqu’à ce que vous nous demandiez de l’effacer.', 'Nous ne pouvons pas lire cette copie si la discussion était chiffrée.'],
              ['Photos à ouvrir une fois', 'Effacées quand tout le monde les a ouvertes, ou après 14 jours.', ''],
              ['Stories', 'De 6 à 48 heures, selon votre choix. Ensuite la story, son fichier et la liste des personnes qui l’ont vue sont effacés.', ''],
              ['Sauvegarde chiffrée des discussions', 'Jusqu’à ce que vous la supprimiez, qu’une nouvelle la remplace ou que vous supprimiez votre compte.', ''],
              ['Traductions dans les salons ouverts', '30 jours.', ''],
              ['Aperçus de liens', 'Un jour sur notre serveur ; l’aperçu reste dans le message.', ''],
              ['Codes de connexion', 'Un jour.', ''],
              ['Signalements', 'Aussi longtemps que nécessaire pour protéger les personnes.', 'Ils peuvent rester après la suppression d’un compte.'],
            ],
          },
        },
        { p: 'Les copies de sécurité de notre base de données peuvent contenir des données supprimées pendant un temps limité, jusqu’à ce que des copies plus récentes les remplacent.' },
      ],
    },
    {
      id: 'delete', title: 'Supprimer votre compte',
      blocks: [
        { p: 'Dans l’application : **Paramètres → Supprimer le compte**. C’est fait aussitôt. Sans l’application : écrivez-nous. Ce qui est supprimé et ce qui reste est expliqué sur [cette page]({deleteUrl}).' },
      ],
    },
    {
      id: 'rights', title: 'Vos droits',
      blocks: [
        { p: 'Où que vous viviez, vous pouvez nous demander une copie de vos données, leur correction, leur suppression, ou d’arrêter de les utiliser pour un but que vous refusez. Vous pouvez voir, modifier ou supprimer vous-même la plupart d’entre elles dans l’application. Pour le reste : {contact}. Nous répondons sous 30 jours, et nous pouvons vous demander d’écrire depuis l’e-mail de votre compte pour être sûrs que c’est bien vous.' },
        { p: 'Nous utilisons vos données pour fournir le service auquel vous vous êtes inscrit, pour sa sécurité (notre intérêt légitime), pour respecter la loi et, pour les autorisations et fonctions facultatives, parce que vous avez dit oui. Vous pouvez retirer cet accord à tout moment. Vous pouvez aussi vous plaindre à l’autorité de protection des données de votre pays.' },
      ],
    },
    {
      id: 'children', title: 'Enfants',
      blocks: [
        { p: '{app} n’est pas destinée aux enfants de moins de 13 ans, ni à ceux qui n’ont pas l’âge auquel la loi de leur pays leur permet d’accepter seuls cette politique. Si vous pensez qu’un enfant a un compte, dites-le-nous et nous le supprimerons.' },
      ],
    },
    {
      id: 'security', title: 'Sécurité et lieu de conservation',
      blocks: [
        { p: 'Tout ce qui circule entre votre téléphone et nos serveurs est chiffré. Les textes des messages sont chiffrés dans notre base de données, et l’accès est réservé à notre équipe. Aucun système n’est parfaitement sûr : si quelque chose de grave arrive à vos données, nous vous le dirons.' },
        { p: 'Nos serveurs et les entreprises ci-dessus peuvent se trouver dans un autre pays que le vôtre, y compris aux États-Unis. Nous n’utilisons que des entreprises qui s’engagent à protéger les données qu’elles traitent pour nous.' },
      ],
    },
    {
      id: 'changes', title: 'Modifications',
      blocks: [
        { p: 'Quand nous modifions cette politique, nous changeons la date en haut. Si le changement est important, nous vous le disons aussi dans l’application avant qu’il s’applique.' },
      ],
    },
    {
      id: 'contact', title: 'Contact',
      blocks: [{ p: '{whoStart}{address}. {contactLong}' }],
    },
  ],
}

export const privacy: Record<string, LegalDoc> = { en, fr }
