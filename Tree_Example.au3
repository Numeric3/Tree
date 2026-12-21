; ===============================================================================================================================
; Tree_Example.au3 - worked examples for Tree.au3
;
; Every example checks its own result: the script exits with the number of
; failures (0 = everything worked). Run it with AutoIt3.exe directly.
;
;   1. organisation chart .... names, find, path, move a subtree
;   2. dialogue tree ......... payloads per node, walk, choices
;   3. arithmetic AST ........ evaluate a tree bottom-up (post-order)
;   4. file system index ..... add whole paths, export / import round trip
;   5. multiple instances .... two trees at once, ids of one never leak in the other
; ===============================================================================================================================

#include "Tree.au3"

Global $iFails = 0
Func Check($b, $s)
	If $b Then
		ConsoleWrite("ok   " & $s & @CRLF)
	Else
		$iFails += 1
		ConsoleWrite("FAIL " & $s & @CRLF)
	EndIf
EndFunc

; -----------------------------------------------------------------------------------------------
; 1. Organisation chart
; -----------------------------------------------------------------------------------------------
Tree_Create("ACME")
Local $iRoot = Tree_Root()
Local $iRnd = Tree_Add($iRoot, "R&D")
Local $iOps = Tree_Add($iRoot, "Operations")
Local $iTeam = Tree_Add($iRnd, "", "Team A")
Tree_Add($iTeam, "", "Alice")
Tree_Add($iTeam, "", "Bob")
Check(Tree_Find("Team A") = $iTeam, "trouver un noeud par son nom")
Check(Tree_Depth($iTeam) = 2, "profondeur de Team A = 2")
Local $aPath
Tree_PathTo($iTeam, $aPath)
Check($aPath[1] = $iRoot And $aPath[2] = $iRnd And $aPath[3] = $iTeam, "chemin racine -> R&D -> Team A")
; Team A passe sous Operations : le sous-arbre entier (Alice, Bob) suit
Tree_Move($iTeam, $iOps)
Check(Tree_Parent($iTeam) = $iOps, "deplacement de l'equipe sous Operations")
Check(Tree_Depth($iTeam) = 2, "profondeur inchangee (Operations est a 1)")
; interdiction de deplacer un noeud sous un de ses descendants (cycle) :
; Operations est au-dessus de Team A
Local $iMove = Tree_Move($iOps, $iTeam)
Check($iMove = 0 And @error = $TREE_E_CYCLE, "deplacement cyclique refuse")

; -----------------------------------------------------------------------------------------------
; 2. Dialogue tree: each node carries the line as payload
; -----------------------------------------------------------------------------------------------
Tree_Create("start")
Local $iStart = Tree_Root()
Tree_SetData($iStart, "Hello, traveler.")
Local $iQ1 = Tree_Add($iStart, "Who are you?")
Local $iQ2 = Tree_Add($iStart, "Where is the village?")
Tree_Add($iQ1, "A friend.")
Tree_Add($iQ1, "None of your business.")
Tree_Add($iQ2, "Just east, past the bridge.")
Check(Tree_NChildren($iStart) = 2, "deux choix possibles au depart")
Check(Tree_GetData($iQ2) = "Where is the village?", "payload lu")
; parcours preordre : affiche chaque replique
Global $sLines = ""
Tree_Walk("DialoguePrint")
Check(StringInStr($sLines, "past the bridge") > 0, "le parcours voit toutes les repliques")
Func DialoguePrint($iNode)
	$sLines &= Tree_Depth($iNode) & ":" & Tree_GetData($iNode) & @LF
	Return 1
EndFunc

; -----------------------------------------------------------------------------------------------
; 3. Arithmetic AST of (1 + 2) * 3, evaluated bottom-up
; -----------------------------------------------------------------------------------------------
Tree_Create("expr")
Local $iMul = Tree_Root()
Tree_SetData($iMul, "*")
Local $iPlus = Tree_Add($iMul, "+")
Tree_Add($iMul, "3")
Tree_Add($iPlus, "1")
Tree_Add($iPlus, "2")
; evaluation recursive : il faut les enfants AVANT le parent (Tree_Walk est
; preordre, donc on descend par Tree_Children)
Check(EvalNode($iMul) = 9, "AST evalue : (1 + 2) * 3 = 9")
Func EvalNode($iNode)
	Local $v = Tree_GetData($iNode)
	If $v <> "+" And $v <> "*" Then Return Number($v)
	Local $aKids
	Tree_Children($iNode, $aKids)
	Local $a = EvalNode($aKids[1]), $b = EvalNode($aKids[2])
	If $v = "+" Then Return $a + $b
	Return $a * $b
EndFunc

; -----------------------------------------------------------------------------------------------
; 4. File system index: whole paths in one call, then a round trip through a file
; -----------------------------------------------------------------------------------------------
Tree_Create("C:")
Tree_AddPath("Users\lenovo\Music")
Tree_AddPath("Users\lenovo\Documents\Aurora")
Tree_AddPath("Windows\System32")
Local $iMusic = Tree_Find("Music")
Check($iMusic > 0, "Music indexe")
Check(Tree_PathTo($iMusic, $aPath) = 4, "chemin complet : C: -> Users -> lenovo -> Music (4 noeuds)")
Check(Tree_SubtreeSize($iMusic) = 1, "Music est une feuille")
Local $sFile = @ScriptDir & "\Tree_Example_export.txt"
Local $iExported = Tree_Export($sFile)
Local $iImported = Tree_Import($sFile)
FileDelete($sFile)
Check($iImported = $iExported - 1, "export puis import : " & $iImported & " noeuds")
Check(Tree_Find("Aurora") > 0, "Aurora retrouve apres import")

; -----------------------------------------------------------------------------------------------
; 5. Multiple instances: the same node ids never resolve in the other tree
; -----------------------------------------------------------------------------------------------
Local $hMain = Tree_Current()
Local $hSecond = Tree_New("Second")
Check(Tree_Current() = $hSecond, "l'instance Second est courante")
Tree_Add(Tree_Root(), "fils de Second")
Check(Tree_Find("Aurora") = 0, "Aurora n'existe pas dans Second")
Tree_Use($hMain)
Check(Tree_Find("Aurora") > 0, "Aurora retrouve dans la premiere instance")
Tree_Free($hSecond)

ConsoleWrite(@CRLF & "Tree_Example : " & $iFails & " failure(s) - " & (@AutoItX64 ? "x64" : "x86") & @CRLF)
Exit $iFails
