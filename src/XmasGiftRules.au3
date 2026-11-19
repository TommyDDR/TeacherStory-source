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
; Le contenu du cadeau n'est connu ni des sources ni du wiki : ici, un cadeau
; ouvert donne toujours un objet de collection de l'evenement « xmas », tire au
; poids de sa rarete (table commune de CollectionItemWeights, issue #1272).
; ============================================================================

; Cadeaux gagnes par mission terminee pendant Noel.
Global Const $XMAS_GIFTS_PER_MISSION = 1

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
