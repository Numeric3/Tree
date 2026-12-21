; ===============================================================================================================================
; Tree_Test.au3 - model-based test of Tree.au3
;
; A simple reference model (Map of arrays) is kept in parallel with the UDF and
; compared after EVERY random operation: parent, depth, name, data, ordered
; children, count. Tree_Validate must also stay green.
;
; Usage: AutoIt3.exe Tree_Test.au3 [-quick]
; Exit : 0 = all checks passed, 1 = failures (details in Tree_Test.log)
; ===============================================================================================================================

#include "Tree.au3"

; --- mini deterministic RNG (AutoIt's Random seed is not reproducible) ------------------------
Global $__TRng = 2463534242
Func RSeed($s)
	$__TRng = BitXOR($s, 0x9E3779B9)
	If $__TRng = 0 Then $__TRng = 1
EndFunc
Func RNext()
	Local $x = $__TRng
	$x = BitXOR($x, BitShift($x, -13))
	$x = BitXOR($x, BitShift($x, 17))
	$x = BitXOR($x, BitShift($x, -5))
	If $x < 0 Then $x += 2 ^ 32
	$__TRng = $x
	Return $x
EndFunc
Func RInt($lo, $hi)
	Return $lo + Mod(RNext(), $hi - $lo + 1)
EndFunc

; --- harness ---------------------------------------------------------------------------------
Global $iPass = 0, $iFail = 0
Global $hLog = FileOpen(@ScriptDir & "\Tree_Test.log", 2)
Func LogLine($s)
	FileWriteLine($hLog, $s)
EndFunc
Func Check($b, $s)
	If $b Then
		$iPass += 1
	Else
		$iFail += 1
		LogLine("FAIL  " & $s)
	EndIf
EndFunc
Func LogInfo($s)
	LogLine("      " & $s)
EndFunc

; --- reference model -------------------------------------------------------------------------
Global $mParent[], $mName[], $mData[], $mKids[], $mDepth[], $iNextId = 2, $iLive = 1, $iNameSeq = 0
Global $aMFree[1], $iMFreeN = 0 ; LIFO des ids liberes, comme l'UDF
; Depuis les generations, un id public de l'UDF est un HANDLE : on tient les deux
; correspondances modele <-> handle.
Global $mUToM[], $mMToU[]

Func ModelReset()
	Local $e[]
	$mUToM = $e
	$mMToU = $e
	Local $e[]
	$mParent = $e
	$mName = $e
	$mData = $e
	$mKids = $e
	$mDepth = $e
	ReDim $aMFree[1]
	$iMFreeN = 0
	$iNextId = 2
	$iLive = 1
	$mParent[1] = 0
	$mName[1] = "root"
	$mData[1] = ""
	$mDepth[1] = 0
	Local $k[0]
	$mKids[1] = $k
EndFunc

Func ModelLiveIds()
	Local $a[0], $n = 0
	For $id = 1 To $iNextId - 1
		If Not MapExists($mParent, $id) Then ContinueLoop
		ReDim $a[$n + 1]
		$a[$n] = $id
		$n += 1
	Next
	Return $a
EndFunc

Func ModelIsAncestor($a, $n)
	Local $c = $mParent[$n]
	While $c <> 0
		If $c = $a Then Return True
		$c = $mParent[$c]
	WEnd
	Return False
EndFunc

Func ModelFind($sName)
	For $id = 1 To $iNextId - 1
		If Not MapExists($mParent, $id) Then ContinueLoop
		If $mName[$id] = $sName Then Return $id
	Next
	Return 0
EndFunc

Func ModelFixDepth($id)
	Local $stack[1] = [$id], $top = 1
	$mDepth[$id] = $mDepth[$mParent[$id]] + 1
	While $top > 0
		$top -= 1
		Local $cur = $stack[$top]
		Local $kids = $mKids[$cur]
		For $k = 0 To UBound($kids) - 1
			$mDepth[$kids[$k]] = $mDepth[$cur] + 1
			ReDim $stack[$top + 1]
			$stack[$top] = $kids[$k]
			$top += 1
		Next
	WEnd
EndFunc

; ids liberes : l'UDF les recycle en LIFO (le test force Tree_Rebuild avant
; chaque suppression pour que le mode 2 libere en ordre preordre, comme ici)
Func ModelFreePush($id)
	ReDim $aMFree[$iMFreeN + 1]
	$aMFree[$iMFreeN] = $id
	$iMFreeN += 1
EndFunc

; liste preordre du sous-arbre du modele
Func ModelPreorder($id, ByRef $aOut, ByRef $n)
	ReDim $aOut[$n + 1]
	$aOut[$n] = $id
	$n += 1
	Local $kids = $mKids[$id]
	For $k = 0 To UBound($kids) - 1
		ModelPreorder($kids[$k], $aOut, $n)
	Next
EndFunc

Func ModelAlloc()
	If $iMFreeN > 0 Then
		$iMFreeN -= 1
		Return $aMFree[$iMFreeN]
	EndIf
	$iNextId += 1
	Return $iNextId - 1
EndFunc

Func ModelAdd($iParent, $vData, $sName)
	If Not MapExists($mParent, $iParent) Then Return SetError(1, 0, 0)
	If $sName <> "" And ModelFind($sName) <> 0 Then Return SetError(6, 0, 0)
	Local $id = ModelAlloc()
	$iLive += 1
	$mParent[$id] = $iParent
	$mName[$id] = $sName
	$mData[$id] = $vData
	$mDepth[$id] = $mDepth[$iParent] + 1
	Local $k[0]
	$mKids[$id] = $k
	Local $pk = $mKids[$iParent]
	ReDim $pk[UBound($pk) + 1]
	$pk[UBound($pk) - 1] = $id
	$mKids[$iParent] = $pk
	Return SetError(0, 0, $id)
EndFunc

; supprime le sous-arbre en poussant les ids en preordre sur la liste libre
Func ModelDropSubtree($id)
	Local $a[1], $n = 0
	ModelPreorder($id, $a, $n)
	For $k = 0 To $n - 1
		ModelFreePush($a[$k])
		MapRemove($mParent, $a[$k])
		MapRemove($mName, $a[$k])
		MapRemove($mData, $a[$k])
		MapRemove($mKids, $a[$k])
		MapRemove($mDepth, $a[$k])
		$iLive -= 1
	Next
	Return $n
EndFunc

Func ModelRemove($id, $iMode)
	If Not MapExists($mParent, $id) Then Return SetError(1, 0, 0)
	If $id = 1 Then Return SetError(9, 0, 0)
	Local $pk = $mKids[$mParent[$id]]
	Local $nk = $mKids[$id]
	If $iMode = 0 And UBound($nk) > 0 Then Return SetError(5, UBound($nk), 0)
	; retire $id de la liste du parent
	Local $idx = -1
	For $k = 0 To UBound($pk) - 1
		If $pk[$k] = $id Then $idx = $k
	Next
	Local $new[UBound($pk) - 1], $w = 0
	For $k = 0 To UBound($pk) - 1
		If $k = $idx Then ContinueLoop
		$new[$w] = $pk[$k]
		$w += 1
	Next
	If $iMode = 1 Then
		; les enfants sont ajoutes a la FIN de la chaine du grand-parent
		For $k = 0 To UBound($nk) - 1
			ReDim $new[$w + 1]
			$new[$w] = $nk[$k]
			$mParent[$nk[$k]] = $mParent[$id]
			$w += 1
		Next
	EndIf
	$mKids[$mParent[$id]] = $new
	If $iMode = 1 Then
		For $k = 0 To UBound($nk) - 1
			ModelFixDepth($nk[$k])
		Next
		ModelFreePush($id)
		MapRemove($mParent, $id)
		MapRemove($mName, $id)
		MapRemove($mData, $id)
		MapRemove($mKids, $id)
		MapRemove($mDepth, $id)
		$iLive -= 1
	ElseIf $iMode = 2 Then
		Local $iDrop = ModelDropSubtree($id)
		Return SetError(0, 0, $iDrop)
	Else
		ModelFreePush($id)
		MapRemove($mParent, $id)
		MapRemove($mName, $id)
		MapRemove($mData, $id)
		MapRemove($mKids, $id)
		MapRemove($mDepth, $id)
		$iLive -= 1
	EndIf
	Return SetError(0, 0, 1)
EndFunc

Func ModelMove($id, $np)
	If Not MapExists($mParent, $id) Or Not MapExists($mParent, $np) Then Return SetError(1, 0, 0)
	If $id = 1 Then Return SetError(9, 0, 0)
	If $id = $np Or ModelIsAncestor($id, $np) Then Return SetError(4, 0, 0)
	If $mParent[$id] = $np Then Return SetError(0, 1, 1)
	Local $pk = $mKids[$mParent[$id]], $new[UBound($pk) - 1], $w = 0
	For $k = 0 To UBound($pk) - 1
		If $pk[$k] = $id Then ContinueLoop
		$new[$w] = $pk[$k]
		$w += 1
	Next
	$mKids[$mParent[$id]] = $new
	Local $nk = $mKids[$np]
	ReDim $nk[UBound($nk) + 1]
	$nk[UBound($nk) - 1] = $id
	$mKids[$np] = $nk
	$mParent[$id] = $np
	ModelFixDepth($id)
	Return SetError(0, 0, 1)
EndFunc

; --- comparaison modele / UDF -------------------------------------------------------------------
Func KidsEqual($iNode, $aModel)
	Local $aUdf[1]
	Local $n = Tree_Children($mMToU[$iNode], $aUdf)
	If $n <> UBound($aModel) Then Return False
	For $k = 0 To $n - 1
		If $mUToM[$aUdf[$k + 1]] <> $aModel[$k] Then Return False
	Next
	Return True
EndFunc

Func CompareModel($sWhere)
	Local $sMsg = ""
	If Tree_Count() <> $iLive Then $sMsg &= " count(" & Tree_Count() & "!=" & $iLive & ")"
	For $id = 1 To $iNextId - 1
		If Not MapExists($mParent, $id) Then ContinueLoop
		Local $u = $mMToU[$id]
		Local $iPar = Tree_Parent($u)
		Local $iParM = 0
		If $iPar <> 0 Then $iParM = $mUToM[$iPar]
		If $iParM <> $mParent[$id] Then $sMsg &= " parent(" & $id & ")"
		If Tree_Depth($u) <> $mDepth[$id] Then $sMsg &= " depth(" & $id & ":" & Tree_Depth($u) & "!=" & $mDepth[$id] & ")"
		If Tree_Name($u) <> $mName[$id] Then $sMsg &= " name(" & $id & ")"
		If Tree_GetData($u) <> $mData[$id] Then $sMsg &= " data(" & $id & ")"
		If Not KidsEqual($id, $mKids[$id]) Then $sMsg &= " kids(" & $id & ")"
	Next
	If $sMsg <> "" Then
		Check(False, $sWhere & " : modele different :" & $sMsg)
		DumpBoth()
		Return False
	EndIf
	Return True
EndFunc

; dump unique (premiere divergence) pour diagnostiquer
Global $bDumped = False
Func _Join($a)
	Local $s = ""
	For $k = 0 To UBound($a) - 1
		If $k > 0 Then $s &= ","
		$s &= $a[$k]
	Next
	Return $s
EndFunc
Func DumpBoth()
	If $bDumped Then Return
	$bDumped = True
	LogInfo("--- modele --- cles vivantes : " & _Join(MapKeys($mParent)))
	For $id = 1 To $iNextId - 1
		If Not MapExists($mParent, $id) Then ContinueLoop
		LogInfo("  m" & $id & " parent=" & $mParent[$id] & " name=" & $mName[$id] & " u=" & $mMToU[$id])
	Next
	LogInfo("--- UDF (parcours) ---")
	Tree_Walk("DumpUdfCB")
	LogInfo("--- fin ---")
EndFunc

Func DumpUdfCB($u)
	LogInfo("  u" & $u & " parent=" & Tree_Parent($u) & " name=" & Tree_Name($u) & " depth=" & Tree_Depth($u))
	Return 1
EndFunc

; --- execution ---------------------------------------------------------------------------------
Local $bQuick = StringInStr($CmdLineRaw, "-quick") > 0
Local $iOps = 3000
If $bQuick Then $iOps = 300
LogLine("Tree_Test on " & @AutoItVersion & " - " & (@AutoItX64 ? "x64" : "x86") & " - " & $iOps & " operations")
RSeed(12345)

Local $iCap = Tree_Create("root", 1024)
Check(@error = 0 And $iCap >= 1024, "Tree_Create rend la capacite")
ModelReset()
; la racine du modele (id 1) correspond au handle de Tree_Root
$mMToU[1] = Tree_Root()
$mUToM[$mMToU[1]] = 1
Check(Tree_Validate() = 1, "arbre initial valide")

Local $bModelOk = True
For $t = 1 To $iOps
	Local $aLive = ModelLiveIds()
	Local $id = $aLive[RInt(0, UBound($aLive) - 1)]
	Local $op = RInt(0, 5)
	Switch $op
		Case 0 ; ajout
			Local $sName = ""
			If RInt(0, 2) = 0 Then
				$iNameSeq += 1
				$sName = "n" & $iNameSeq
			EndIf
			Local $vData = "d" & $t
			Local $iU = Tree_Add($mMToU[$id], $vData, $sName)
			Local $eU = @error
			Local $iM = ModelAdd($id, $vData, $sName)
			Local $eM = @error
			If $eU <> $eM Then
				$bModelOk = False
				LogInfo("op " & $t & " add : @error UDF " & $eU & " != modele " & $eM)
			ElseIf $eU = 0 Then
				$mUToM[$iU] = $iM
				$mMToU[$iM] = $iU
			EndIf
		Case 1 ; suppression
			Local $iMode = RInt(0, 2)
			; index propre => le mode 2 libere en preordre, comme le modele
			Tree_Rebuild()
			Local $iU = Tree_Remove($mMToU[$id], $iMode)
			Local $eU = @error
			Local $iM = ModelRemove($id, $iMode)
			Local $eM = @error
			If $eU <> $eM Or $iU <> $iM Then
				$bModelOk = False
				LogInfo("op " & $t & " remove(" & $iMode & ") : UDF " & $iU & "/" & $eU & " modele " & $iM & "/" & $eM)
			EndIf
		Case 2 ; deplacement
			Local $np = $aLive[RInt(0, UBound($aLive) - 1)]
			Local $iU = Tree_Move($mMToU[$id], $mMToU[$np])
			Local $eU = @error
			Local $iM = ModelMove($id, $np)
			Local $eM = @error
			If $eU <> $eM Then
				$bModelOk = False
				LogInfo("op " & $t & " move : @error UDF " & $eU & " != modele " & $eM)
			EndIf
		Case 3 ; renommage
			Local $sName = ""
			If RInt(0, 1) = 0 Then
				$iNameSeq += 1
				$sName = "n" & $iNameSeq
			EndIf
			Local $iU = Tree_SetName($mMToU[$id], $sName)
			Local $eU = @error
			Local $eM = 0
			If $sName <> "" And ModelFind($sName) <> 0 And ModelFind($sName) <> $id Then
				$eM = 6
			Else
				$mName[$id] = $sName
			EndIf
			If $eU <> $eM Then
				$bModelOk = False
				LogInfo("op " & $t & " rename : @error UDF " & $eU & " != modele " & $eM)
			EndIf
		Case 4 ; donnee
			Local $v = "x" & $t
			Tree_SetData($mMToU[$id], $v)
			$mData[$id] = $v
		Case 5 ; recherche d'un nom existant
			Local $sName = $mName[$id]
			If $sName <> "" Then
				If Tree_Find($sName) <> $mMToU[$id] Then
					$bModelOk = False
					LogInfo("op " & $t & " find(" & $sName & ") != " & $id)
				EndIf
			EndIf
	EndSwitch
	If Not CompareModel("op " & $t) Then $bModelOk = False
	If Mod($t, 100) = 0 Then
		If Tree_Validate() <> 1 Then
			$bModelOk = False
			LogInfo("op " & $t & " : Tree_Validate a echoue, @error " & @error & " @extended " & @extended)
		EndIf
	EndIf
Next
Check($bModelOk, "3000 operations aleatoires conformes au modele")
Check(Tree_Validate() = 1, "arbre final valide")

; --- export / import -------------------------------------------------------------------------
Global $sCollected = ""
Func CollectDataCB($iNode)
	$sCollected &= "<" & Tree_GetData($iNode) & ">"
	Return 1
EndFunc

Local $sFile = @ScriptDir & "\Tree_Test_export.txt"
; payload piege : tab, CR/LF
Local $idTrap = Tree_Add(1, "a" & @TAB & "b" & @CRLF & "c", "")
$sCollected = ""
Tree_Walk("CollectDataCB")
Local $sBefore = $sCollected
Local $iExp = Tree_Export($sFile)
Check($iExp = Tree_Count(), "Tree_Export ecrit tous les noeuds (" & $iExp & ")")
Local $iCnt = Tree_Count()
Local $iImp = Tree_Import($sFile)
Check($iImp = $iCnt - 1, "Tree_Import relit l'export (" & $iImp & ")")
$sCollected = ""
Tree_Walk("CollectDataCB")
Check($sCollected = $sBefore, "export/import conserve EXACTEMENT les payloads (tab, CRLF)")
Check(Tree_Validate() = 1, "arbre importe valide")
FileDelete($sFile)

; --- parcours avec mutation ------------------------------------------------------------------
; un callback qui supprime le noeud courant : implemente plus bas
Global $iWalkVisits = 0
Local $iWalked = Tree_Walk("TestWalkRemove")
Check(@error = 0, "Tree_Walk avec suppression dans le callback termine")
Check(Tree_Validate() = 1, "arbre valide apres le parcours mutateur")

Func TestWalkRemove($iNode)
	$iWalkVisits += 1
	If $iNode <> 1 Then Tree_Remove($iNode, 2)
	Return 1
EndFunc

; --- maxdepth exact apres suppression + Rebuild -----------------------------------------------
Tree_Create("root", 64)
Local $cur = 1
For $k = 1 To 10
	$cur = Tree_Add($cur, "", "")
Next
Local $iMaxBefore = Tree_Info("maxdepth")
Tree_Remove($cur, 2)
Tree_Rebuild()
Local $iMaxAfter = Tree_Info("maxdepth")
LogInfo("maxdepth : " & $iMaxBefore & " -> " & $iMaxAfter)
Check($iMaxBefore = 10, "maxdepth avant suppression = 10")
Check($iMaxAfter = 9, "maxdepth recalcule apres suppression + Rebuild = 9")

; --- multi-instance ---------------------------------------------------------------------------
If 1 Then ; IsFunc renvoie toujours 0 sur ce build
	Local $hA = Tree_New("A", 32)
	Check(@error = 0 And $hA > 0, "Tree_New rend une instance")
	Local $a1 = Tree_Add(1, "da1", "na1")
	Local $a2 = Tree_Add(1, "da2", "na2")
	Local $a3 = Tree_Add($a1, "da3", "na3")
	Local $hB = Tree_New("B", 32)
	Check(Tree_Current() = $hB, "B est courante apres Tree_New")
	Check(Tree_Count() = 1, "B est vierge (1 noeud)")
	Local $b1 = Tree_Add(1, "db1", "nb1")
	Check(Tree_Count() = 2, "B grandit")
	Check(Tree_Use($hA) = $hA, "Tree_Use ramene A")
	Check(Tree_Current() = $hA, "A est courante")
	Check(Tree_Count() = 4, "A est intacte (4 noeuds)")
	Check(Tree_Find("na1") = $a1 And Tree_Find("na2") = $a2 And Tree_Find("na3") = $a3, "les noms de A sont intacts")
	Check(Tree_Find("nb1") = 0, "le nom de B n'est pas dans A")
	Tree_Remove($a2, 0)
	Check(Tree_Use($hB) = $hB, "retour a B")
	Check(Tree_Count() = 2, "B est inchangee")
	Check(Tree_Find("nb1") = $b1, "le nom de B est intact")
	Check(Tree_Use($hA) = $hA, "encore A")
	Check(Tree_Count() = 3, "la suppression faite dans A a tenu")
	Check(Tree_Free($hB) = 1, "B liberee")
	Local $iUse = Tree_Use($hB), $iUseErr = @error
	Check($iUse = 0 And $iUseErr = $TREE_E_ARG, "utiliser une instance liberee : $TREE_E_ARG")
	Check(Tree_Free($hA) = 1, "A liberee")
	Check(Tree_Current() = 0, "plus d'instance courante")
	Check(Tree_Create("root2", 16) >= 16, "Tree_Create remarche apres liberation")
Else
	LogInfo("multi-instance absent de cette version")
EndIf

; --- generations : un handle stocke ne redevient jamais vivant --------------------------------
Tree_Create("root", 8)
Local $hOld = Tree_Add(1, "vieux", "")
Tree_Remove($hOld, 0)
Local $hNew = Tree_Add(1, "neuf", "") ; recycle probablement le meme slot
Check($hOld <> $hNew, "un slot recycle rend un handle different")
Local $iPar = Tree_Parent($hOld), $iParErr = @error
Check($iPar = 0 And $iParErr = $TREE_E_NODE, "l'ancien handle est rejete ($TREE_E_NODE)")
Check(Tree_Parent($hNew) = Tree_Root(), "le nouveau handle fonctionne")
Local $aOld[100], $bAllDead = True
For $t = 1 To 100
	Local $h = Tree_Add(1, "", "")
	$aOld[$t - 1] = $h
	Tree_Remove($h, 0)
Next
For $k = 0 To 99
	Local $r = Tree_GetData($aOld[$k])
	If @error <> $TREE_E_NODE Then $bAllDead = False
Next
Check($bAllDead, "100 handles liberes restent rejetes apres recyclage")

; --- variables ByRef non initialisees (un ReDim aveugle est fatal en AutoIt) ----------------
Tree_Create("root", 8)
Local $aFreshKids
Local $nFresh = Tree_Children(Tree_Root(), $aFreshKids)
Check($nFresh = 0 And IsArray($aFreshKids), "Tree_Children accepte une variable non initialisee")
Local $aFreshPath
Local $nPath = Tree_PathTo(Tree_Root(), $aFreshPath)
Check($nPath = 1 And $aFreshPath[1] = Tree_Root(), "Tree_PathTo accepte une variable non initialisee")

LogLine("")
LogLine($iPass & " passed, " & $iFail & " failed")
FileClose($hLog)
If $iFail = 0 Then Exit 0
Exit 1
