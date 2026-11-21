#include-once
#include "CollectionItemWeights.au3"

; ============================================================================
; Cadeaux de Noel (issue #1271) -- regles pures.
;
; Dans l'original, pendant le mod de monde « xmas », chaque mission terminee
; rapportait un cadeau (XmasGift dans _extraInv, gere par le serveur) ; l'action
; « Ouvrir un cadeau » (SROpenGift / HOpenGift, rapide et gratuite) en affichait
; le nombre sur son icone (Manager.hx l. 8297) et renvoyait vers le site.
;
; Le contenu du cadeau n'est connu ni des sources ni du wiki. Ici (issue #1390),
; il est tire a l'ouverture en deux temps : une categorie parmi trois, a chances
; egales, puis un lot dans cette categorie :
;   - experience : 5 a 10 XP (sans le bonus de Noel) ;
;   - objet : Batoit (taille du niveau de James), Eponge ou Twinoide ;
;   - objet de collection de l'evenement « xmas », tire au poids de sa rarete
;     (table commune de CollectionItemWeights, issue #1272).
; Les tirages prennent un jet dans [0, 1[ (Random()) pour rester testables.
; ============================================================================

; Cadeaux gagnes par mission terminee pendant Noel.
Global Const $XMAS_GIFTS_PER_MISSION = 1

; Categories du contenu d'un cadeau.
Global Const $XMAS_GIFT_KIND_XP = 0
Global Const $XMAS_GIFT_KIND_ITEM = 1
Global Const $XMAS_GIFT_KIND_COLLECTION = 2
Global Const $XMAS_GIFT_KIND_COUNT = 3

; Bornes de l'XP d'un cadeau (incluses).
Global Const $XMAS_GIFT_XP_MIN = 5
Global Const $XMAS_GIFT_XP_MAX = 10

; Objets d'un cadeau : index de la barre d'objets (Batoit, Eponge, Twinoide).
Global Const $XMAS_GIFT_ITEM_SLOT_COUNT = 3

; Indice tire uniformement parmi $iCount pour un jet dans [0, 1[ (jet hors
; bornes ramene dans l'intervalle).
Func XmasGiftRules_PickIndex($fRoll, $iCount)
    If $iCount <= 0 Then Return 0
    Local $iIndex = Int(Number($fRoll) * $iCount)
    If $iIndex < 0 Then Return 0
    If $iIndex >= $iCount Then Return $iCount - 1
    Return $iIndex
EndFunc

; Categorie du contenu d'un cadeau : chances egales.
Func XmasGiftRules_DrawKind($fRoll)
    Return XmasGiftRules_PickIndex($fRoll, $XMAS_GIFT_KIND_COUNT)
EndFunc

; XP d'un cadeau, de $XMAS_GIFT_XP_MIN a $XMAS_GIFT_XP_MAX a chances egales.
Func XmasGiftRules_DrawXp($fRoll)
    Return $XMAS_GIFT_XP_MIN + XmasGiftRules_PickIndex($fRoll, $XMAS_GIFT_XP_MAX - $XMAS_GIFT_XP_MIN + 1)
EndFunc

; Objet d'un cadeau : index de la barre d'objets, a chances egales.
Func XmasGiftRules_DrawItemSlot($fRoll)
    Return XmasGiftRules_PickIndex($fRoll, $XMAS_GIFT_ITEM_SLOT_COUNT)
EndFunc

; Cle i18n du nom de la categorie, pour le message d'ouverture.
Func XmasGiftRules_KindLabelKey($iKind)
    Switch Int($iKind)
        Case $XMAS_GIFT_KIND_XP
            Return "XmasGift_KindXp"
        Case $XMAS_GIFT_KIND_ITEM
            Return "XmasGift_KindItem"
    EndSwitch
    Return "XmasGift_KindCollection"
EndFunc

; Cadeaux rapportes par une mission terminee : un si Noel est actif.
Func XmasGiftRules_GiftsForMission($bXmas)
    If $bXmas Then Return $XMAS_GIFTS_PER_MISSION
    Return 0
EndFunc

; Stock apres une mission terminee.
Func XmasGiftRules_StockAfterMission($iStock, $bXmas)
    Return XmasGiftRules_Normalize($iStock) + XmasGiftRules_GiftsForMission($bXmas)
EndFunc

; L'action « Ouvrir un cadeau » n'existe que s'il reste au moins un cadeau.
Func XmasGiftRules_CanOpen($iStock)
    Return (XmasGiftRules_Normalize($iStock) >= 1)
EndFunc

; Stock apres l'ouverture d'un cadeau (jamais negatif).
Func XmasGiftRules_StockAfterOpen($iStock)
    Local $iLeft = XmasGiftRules_Normalize($iStock) - 1
    If $iLeft < 0 Then Return 0
    Return $iLeft
EndFunc

; Stock lu d'une sauvegarde : entier positif ou nul.
Func XmasGiftRules_Normalize($iStock)
    Local $iValue = Int(Number($iStock))
    If $iValue < 0 Then Return 0
    Return $iValue
EndFunc

; Poids d'un objet dans le tirage d'un cadeau : seuls les objets de Noel sortent,
; au poids de leur rarete (toutes raretes permises). Le facteur de l'evenement
; en cours touche tous les objets du tirage : il ne change pas leurs chances.
Func XmasGiftRules_ItemWeight($iRarity, $sItemEvent)
    If String($sItemEvent) <> $COLLECTION_ITEM_EVENT_XMAS Then Return 0
    Return CollectionItemWeights_Get($iRarity, $sItemEvent, $COLLECTION_ITEM_EVENT_XMAS, _
            0, UBound($g_aCollectionItemRarityWeights) - 1)
EndFunc
