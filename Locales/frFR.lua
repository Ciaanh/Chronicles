-- French interface strings. The chronicle itself (events, characters, factions) ships in English only.
local AceLocale = LibStub:GetLibrary("AceLocale-3.0")
local L = AceLocale:NewLocale("Chronicles", "frFR")

if L then
    L["Chronicles"] = "Chronicles"
    L["Description"] = "L'histoire d'Azeroth sur une frise chronologique"
    L["Icon tooltip"] = "Cliquez pour afficher la frise."
    L["CurrentYear"] = "Année actuelle : "
    L["AfterDP"] = " après la Porte des ténèbres"

    -- Year search
    L["Enter year..."] = "Année..."
    L["Go"] = "OK"
    L["TimelineYearInvalid"] = "Entrez un nombre entier"
    L["TimelineYearOutOfRange"] = "De %d à %d"
    L["TimelineYearEmpty"] = "Aucun événement"

    -- Main tabs
    L["TabEvents"] = "Événements"
    L["TabCharacters"] = "Personnages"
    L["TabFactions"] = "Factions"

    -- Navigator
    L["TimelineGoToYear"] = "Aller à"
    L["TimelineZoom"] = "Zoom (années par période)"
    L["TimelineJumpToEra"] = "Aller à une ère"
    L["TimelineChooseEra"] = "Choisir une ère..."
    L["TimelineNoEras"] = "Aucune ère dans les collections actives"
    L["TimelineEraEntry"] = "Année %d  -  %s"
    L["TimelineYearZeroNote"] = "Année 0 = ouverture de la Porte des ténèbres"
    L["TimelineDensityLegendTitle"] = "Événements par période"
    L["TimelineDensityLegendRange"] = "%d-%d"

    -- Period breakdown above the event rail
    L["EventListTypeAll"] = "Tout"
    L["EventListPeriodYear"] = "Année %s"
    L["EventListPeriodYears"] = "Années %s à %s"
    L["EventListPeriodSpan"] = "%s à %s"
    L["EventListTypeChip"] = "%s %d"
    L["EventListBucketYear"] = "Année %d"
    L["EventListBucketYears"] = "Années %d à %d"
    L["EventListBucketCount"] = "%d |4événement:événements;"

    L["Mythos"] = "Mythes"
    L["Futur"] = "Futur"

    -- Collection display names. The expansions keep their English names, as in the French client.
    L["Expansions"] = "Extensions"
    L["Origins"] = "Origines"
    L["Greatwars"] = "Les Grandes Guerres"
    L["Worldofwarcraft"] = "World of Warcraft"
    L["Burningcrusade"] = "The Burning Crusade"
    L["Lichking"] = "Wrath of the Lich King"
    L["Cataclysm"] = "Cataclysm"
    L["Mistsofpandaria"] = "Mists of Pandaria"
    L["Warlords"] = "Warlords of Draenor"
    L["Legion"] = "Legion"
    L["Battleforazeroth"] = "Battle for Azeroth"
    L["Shadowlands"] = "Shadowlands"
    L["Dragonflight"] = "Dragonflight"
    L["Future"] = "Avenir"
    L["Warwithin"] = "The War Within"

    -- Event type display names
    L["event"] = "Événement"
    L["era"] = "Ère"
    L["war"] = "Guerre"
    L["battle"] = "Bataille"
    L["death"] = "Mort"
    L["birth"] = "Naissance"
    L["other"] = "Autre"

    -- Settings
    L["Settings"] = "Réglages"
    L["Event types"] = "Types d'événements"
    L["Collections"] = "Collections"
    L["Event Types"] = "Types d'événements"
    L["Event Collections"] = "Collections d'événements"
    L["SettingsEventTypeCount"] = "%s — %d |4événement:événements;"
    L["SettingsTimelineNowEmpty"] = "Il ne reste aucun événement sur la frise."
    L["EventTypesDescription"] = "Choisissez les types d'événements affichés sur la frise et dans les listes."
    L["CollectionsDescription"] = "Activez ou désactivez des collections pour choisir le contenu disponible."

    -- Search
    L["SearchPlaceholder"] = "Rechercher..."
    L["SearchCharactersPlaceholder"] = "Rechercher un personnage..."
    L["SearchFactionsPlaceholder"] = "Rechercher une faction..."
    L["SearchEventsPlaceholder"] = "Rechercher dans la période..."

    -- Counts
    L["ListCountItems"] = "%d |4élément:éléments;"
    L["ListCountCharacters"] = "%d |4personnage:personnages;"
    L["ListCountFactions"] = "%d |4faction:factions;"
    L["ListCountEvents"] = "%d |4événement:événements;"

    -- List item tooltips
    L["TooltipDefaultItemName"] = "Élément"
    L["TooltipChapterCount"] = "Contenu disponible : %d |4chapitre:chapitres;"
    L["TooltipCreatedBy"] = "Créé par : %s"
    L["TooltipAllegiance"] = "Allégeance : %s"
    L["TooltipRace"] = "Race : %s"

    -- Book view
    L["NoContentAvailable"] = "Aucun contenu disponible"
    L["BookEmptyPromptEvent"] = "Choisissez un événement sur la frise ou dans la liste pour lire sa chronique."
    L["BookEmptyPromptCharacter"] = "Choisissez un personnage dans la liste pour lire sa chronique."
    L["BookEmptyPromptFaction"] = "Choisissez une faction dans la liste pour lire sa chronique."

    -- Timeline header
    L["Previous Page"] = "<"
    L["Next Page"] = ">"
    L["RangeSeparator"] = " à "
    L["TimelineYearLabel"] = "Année %d"
    L["TimelineDensityLegendOver"] = "%d+"
    L["TimelinePeriodTooltipSpan"] = "Années %d à %d"
    L["TimelinePeriodTooltipCount"] = "%d |4événement:événements;"
    L["TimelinePeriodTooltipMore"] = "et %d de plus"

    -- Book
    L["BOOK_CONTENTS_TITLE"] = "Sommaire"
    L["BOOK_CHAPTER_N"] = "Chapitre %d"
    L["BOOK_CHAPTER_HEADER"] = "Chapitre %d : %s"
    L["BOOK_UNTITLED"] = "Sans titre"
    L["BOOK_ERROR_TITLE"] = "Erreur"
    L["BOOK_ERROR_NO_ENTITY"] = "Aucune donnée fournie"
    L["BOOK_ERROR_UNKNOWN"] = "Une erreur inconnue est survenue"
    L["BOOK_ERROR_NO_CONTENT_DATA"] = "Aucune donnée de contenu fournie"
    L["BOOK_ERROR_NO_HTML"] = "Aucun contenu HTML fourni"
    L["BOOK_ERROR_NO_DISPLAY"] = "Composant d'affichage HTML introuvable"
    L["BOOK_NO_CONTENT"] = "Aucun contenu disponible."
    L["BOOK_FRONT_FACTIONS"] = "Factions"
    L["BOOK_FRONT_CHARACTERS"] = "Personnages"
    L["BOOK_FRONT_META_SEPARATOR"] = " · "
    L["BOOK_FRONT_MORE"] = "+ %d de plus"
    L["BOOK_FRONT_PREVIOUS"] = "« %s"
    L["BOOK_FRONT_NEXT"] = "%s »"
    L["BOOK_FRONT_APPEARS_IN"] = "Apparaît dans %d événements"
    L["BOOK_FRONT_APPEARS_IN_ONE"] = "Apparaît dans 1 événement"
    L["BOOK_CONTENTS_PAGE_N"] = "%d"
    L["BOOK_EMPTY_COLLECTIONS"] = "%d collections"
    L["BOOK_EMPTY_COLLECTIONS_ONE"] = "%d collection"
    L["BOOK_EMPTY_ENTITIES"] = "%d entrées"
    L["BOOK_EMPTY_ENTITIES_ONE"] = "%d entrée"
    L["BOOK_DATE_YEAR"] = "Année %d"
    L["BOOK_DATE_YEARS_RANGE"] = "Années %d à %d"
    L["BOOK_DATE_FROM_YEAR"] = "À partir de l'année %d"
    L["BOOK_DATE_UNTIL_YEAR"] = "Jusqu'à l'année %d"

    -- Navigation bar
    L["NavigationBack"] = "Précédent"
    L["NavigationForward"] = "Suivant"
    L["NavigationSeparator"] = "  »  "

    -- Panel above the Characters and Factions rails
    L["FindCharacterLabel"] = "Trouver un personnage"
    L["FindFactionLabel"] = "Trouver une faction"
end
