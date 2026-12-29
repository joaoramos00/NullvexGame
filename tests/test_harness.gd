extends Node
class_name TestHarness

# Base compartilhada das cenas de teste.
#
# POR QUE ISTO EXISTE: em GDScript um `assert` que falha aborta SÓ a função
# atual — a execução volta pro chamador e segue em frente. Testes escritos como
#
#     func _ready():
#         test_a(); test_b()
#         print("ALL TESTS PASSED")
#
# imprimem "ALL TESTS PASSED" mesmo com asserts falhando, e saem com código 0.
# Sete suítes apodreceram em silêncio assim: o jogo mudou, as asserções ficaram
# para trás e ninguém viu, porque a saída continuava dizendo que estava tudo bem.
#
# `check()` conta em vez de abortar, e `finish()` sai com código 1 quando algo
# falhou — então o veredito é o CÓDIGO DE SAÍDA, não o que foi impresso. Quem
# roda a suíte pode confiar em `godot4 --headless ... ; echo $?`.
#
# Um check que falha NÃO interrompe a função (ao contrário do assert), então
# depois de um check sobre `x != null` use `if` antes de tocar em `x`.

var _passed: int = 0
var _failed: int = 0

## Registra um check. Devolve a própria condição, para encadear:
##     if check(node != null, "achou o nó"):
##         check(node.text == "x", "texto certo")
func check(cond: bool, msg: String) -> bool:
	if cond:
		_passed += 1
		print("  PASS: " + msg)
	else:
		_failed += 1
		print("  FAIL: " + msg)
	return cond

## Check de igualdade que já mostra o valor obtido quando falha — é o que
## transforma "FAIL: hp certo" em algo investigável.
func check_eq(got: Variant, want: Variant, msg: String) -> bool:
	if got == want:
		return check(true, msg)
	return check(false, "%s (obtive %s, esperava %s)" % [msg, got, want])

func check_approx(got: float, want: float, msg: String, tol: float = 0.001) -> bool:
	if absf(got - want) <= tol:
		return check(true, msg)
	return check(false, "%s (obtive %f, esperava %f)" % [msg, got, want])

## Fecha a suíte. Código de saída 1 se qualquer check falhou.
func finish(suite: String) -> void:
	if _failed > 0:
		print("TEST FAILURE em %s" % suite)
	print("=== %s: %d passed, %d failed ===" % [suite, _passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
