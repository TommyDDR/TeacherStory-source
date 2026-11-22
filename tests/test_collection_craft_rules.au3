#include-once
#include "..\src\CollectionCraftRules.au3"
#include "..\src\CollectionItemWeights.au3"
#include "_assert.au3"

; Tests des objets de collection assembles (issue #1401).
;
; Contrat teste :
;   1. LE DERNIER element obtenu complete l'objet assemble ; un element qui en
;      laisse d'autres manquants, ou un objet deja possede, ne complete rien.
;   2. UNE SAUVEGARDE qui possede deja tous les elements retrouve l'objet
;      (AllCompleted), sans toucher aux recettes incompletes.
;   3. UN OBJET assemble ne sort jamais d'un tirage (poids nul, evenement
;      jamais en cours).
;   4. UN ELEMENT retire emporte les objets assembles possedes qui en
;      dependent (OwnedUsing, outil de dev #1405).

Func Test_CollectionCraftRules()
    _Test_Section("Objets assembles (#1401)")

    Local $aParts[5][$COLLECTION_CRAFT_COL_MAX] = [ _
            ["freemas", "equer"], ["freemas", "compa"], _
            ["fullapn", "boitier"], ["fullapn", "Flash"], ["fullapn", "objec"]]

    ; --- Dernier element ---------------------------------------------------------
    Local $mOwned[]
    $mOwned["equer"] = True
    _eq(_Test_CraftJoin(CollectionCraftRules_CompletedBy($aParts, $mOwned, "equer")), "", "un element sur deux : rien")
    $mOwned["compa"] = True
    _eq(_Test_CraftJoin(CollectionCraftRules_CompletedBy($aParts, $mOwned, "compa")), "freemas", "dernier element : objet assemble")
    _eq(_Test_CraftJoin(CollectionCraftRules_CompletedBy($aParts, $mOwned, "dundee")), "", "objet sans recette : rien")
    $mOwned["freemas"] = True
    _eq(_Test_CraftJoin(CollectionCraftRules_CompletedBy($aParts, $mOwned, "compa")), "", "objet assemble deja possede : rien")
    _ok(CollectionCraftRules_IsComplete($aParts, $mOwned, "freemas"), "freemas complet")
    _ok(Not CollectionCraftRules_IsComplete($aParts, $mOwned, "fullapn"), "fullapn incomplet")
    _ok(Not CollectionCraftRules_IsComplete($aParts, $mOwned, "inconnu"), "code sans element : jamais complet")
    ; Codes sensibles a la casse, comme le seed (« Flash »).
    $mOwned["boitier"] = True
    $mOwned["objec"] = True
    $mOwned["flash"] = True
    _eq(_Test_CraftJoin(CollectionCraftRules_CompletedBy($aParts, $mOwned, "objec")), "", "casse du code respectee")
    $mOwned["Flash"] = True
    _eq(_Test_CraftJoin(CollectionCraftRules_CompletedBy($aParts, $mOwned, "Flash")), "fullapn", "trois elements : appareil photo")

    ; --- Sauvegarde existante ------------------------------------------------------
    Local $mSave[]
    $mSave["equer"] = True
    $mSave["compa"] = True
    $mSave["boitier"] = True
    _eq(_Test_CraftJoin(CollectionCraftRules_AllCompleted($aParts, $mSave)), "freemas", "sauvegarde : seul l'objet complet")
    $mSave["freemas"] = True
    _eq(_Test_CraftJoin(CollectionCraftRules_AllCompleted($aParts, $mSave)), "", "sauvegarde : objet deja possede")

    ; --- Element retire (outil de dev, #1405) ---------------------------------------
    Local $mDev[]
    $mDev["equer"] = True
    $mDev["compa"] = True
    _eq(_Test_CraftJoin(CollectionCraftRules_OwnedUsing($aParts, $mDev, "compa")), "", "objet assemble non possede : rien")
    $mDev["freemas"] = True
    _eq(_Test_CraftJoin(CollectionCraftRules_OwnedUsing($aParts, $mDev, "compa")), "freemas", "element d'un objet possede : objet assemble")
    _eq(_Test_CraftJoin(CollectionCraftRules_OwnedUsing($aParts, $mDev, "dundee")), "", "objet sans recette : rien")
    _eq(_Test_CraftJoin(CollectionCraftRules_OwnedUsing($aParts, $mDev, "freemas")), "", "objet assemble lui-meme : rien")
    $mDev["fullapn"] = True
    _eq(_Test_CraftJoin(CollectionCraftRules_OwnedUsing($aParts, $mDev, "flash")), "", "casse du code respectee")
    _eq(_Test_CraftJoin(CollectionCraftRules_OwnedUsing($aParts, $mDev, "Flash")), "fullapn", "Flash : appareil photo")

    ; --- Jamais tire ---------------------------------------------------------------
    _eq(CollectionItemWeights_Get(4, $COLLECTION_ITEM_EVENT_CRAFT, $COLLECTION_ITEM_EVENT_NONE, 0, 5), 0, "poids nul hors evenement")
    _eq(CollectionItemWeights_Get(4, $COLLECTION_ITEM_EVENT_CRAFT, $COLLECTION_ITEM_EVENT_XMAS, 0, 5), 0, "poids nul a Noel")
    _ok(CollectionItemWeights_CurrentEvent(True) <> $COLLECTION_ITEM_EVENT_CRAFT And CollectionItemWeights_CurrentEvent(False) <> $COLLECTION_ITEM_EVENT_CRAFT, "jamais l'evenement en cours")
EndFunc

Func _Test_CraftJoin($aCodes)
    Local $s = ""
    For $i = 0 To UBound($aCodes) - 1
        $s &= ($i > 0 ? "," : "") & $aCodes[$i]
    Next
    Return $s
EndFunc
