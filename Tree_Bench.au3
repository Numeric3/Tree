; ===============================================================================================================================
; Tree_Bench.au3 - measures the Tree.au3 operations that decide a design
; choice: API accessor against a direct array read, name index against a
; linear scan, removal, rebuild and export. Writes Tree_Bench.log.
;
; The numbers move with the machine: read them as orders of magnitude.
; ===============================================================================================================================

#include "Tree.au3"

Global $hLog = FileOpen(@ScriptDir & "\Tree_Bench.log", 2)
Func Line($s)
	FileWriteLine($hLog, $s)
EndFunc

; --- build -------------------------------------------------------------------------------------
Local $N = 20000
Local $t = TimerInit()
Tree_Create("root", $N)
For $k = 1 To $N
	Tree_Add(1, "d" & $k, "n" & $k)
Next
Line("ajout de " & $N & " enfants a la racine : " & Round(TimerDiff($t), 1) & " ms")
Line("capacite " & Tree_Capacity() & ", vivants " & Tree_Count())

; --- accessor against direct read ---------------------------------------------------------------
Local $s = 0
$t = TimerInit()
For $k = 1 To 200000
	$s += Tree_Parent(2) ; API
Next
Line("200k Tree_Parent (API) : " & Round(TimerDiff($t), 1) & " ms")

$t = TimerInit()
For $k = 1 To 200000
	$s += $g_aTrParent[2] ; direct
Next
Line("200k lecture directe  : " & Round(TimerDiff($t), 1) & " ms")

; --- name index against linear scan ---------------------------------------------------------------
$t = TimerInit()
For $k = 1 To 2000
	Tree_Find("n" & (Mod($k, $N) + 1))
Next
Line("2000 Tree_Find (Map) : " & Round(TimerDiff($t), 1) & " ms")

$t = TimerInit()
For $k = 1 To 2000
	Local $target = "n" & (Mod($k, $N) + 1)
	Local $c = $g_aTrChild1[1]
	While $c <> 0
		If $g_aTrName[$c] = $target Then ExitLoop
		$c = $g_aTrNext[$c]
	WEnd
Next
Line("2000 scans lineaires  : " & Round(TimerDiff($t), 1) & " ms")

; --- removal ---------------------------------------------------------------------------------------
$t = TimerInit()
For $k = 1 To 2000
	Tree_Remove(Tree_FirstChild(1), 0)
Next
Line("2000 suppressions de feuilles : " & Round(TimerDiff($t), 1) & " ms")

; --- rebuild ----------------------------------------------------------------------------------------
$t = TimerInit()
Tree_Rebuild()
Line("Tree_Rebuild sur " & Tree_Count() & " noeuds : " & Round(TimerDiff($t), 1) & " ms")

; --- export ------------------------------------------------------------------------------------------
$t = TimerInit()
Tree_Export(@ScriptDir & "\Tree_Bench_export.txt")
Line("Tree_Export : " & Round(TimerDiff($t), 1) & " ms")
FileDelete(@ScriptDir & "\Tree_Bench_export.txt")

Line("")
Line("fin : " & Tree_Count() & " noeuds, capacite " & Tree_Capacity() & ", index de noms stale : " & Tree_NameStale())
FileClose($hLog)
Exit 0
