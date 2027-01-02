extends RefCounted
class_name TerrainLinkTable

# Catálogo dos encaixes V06 — GERADO de terrain_links/atlas.json.
#
# É uma tabela const, não leitura de JSON em runtime, pela mesma razão que a
# NyxalSheet é: JSON e DirAccess quebram no PCK exportado. O gate
# tests/test_terrain_links.gd compara esta tabela com o atlas.json e falha se
# as duas divergirem — regerar é editar o JSON e rodar o gate.

const TILE_SIZE := 64      # lado da célula na origem (V06)
const GRID       := Vector2i(4, 4)
const BACK       := 24      # y onde a superfície do topo (3,0) começa
const FEET       := 32      # y onde o pé da Nyxal encosta
const SIDES      := ["R", "L", "D", "U"]

## base (res://) → { "R": res://…, "L": …, "D": …, "U": … }
const VARIANTS := {
	"res://stages/stage_00/Stage_00T.png": {
		"R": "res://terrain_links/Stage_00T_R.png", "L": "res://terrain_links/Stage_00T_L.png",
		"D": "res://terrain_links/Stage_00T_D.png", "U": "res://terrain_links/Stage_00T_U.png",
	},
	"res://stages/stage_01/Stage_01T_z1.png": {
		"R": "res://terrain_links/Stage_01T_z1_R.png", "L": "res://terrain_links/Stage_01T_z1_L.png",
		"D": "res://terrain_links/Stage_01T_z1_D.png", "U": "res://terrain_links/Stage_01T_z1_U.png",
	},
	"res://stages/stage_01/Stage_01T_z2.png": {
		"R": "res://terrain_links/Stage_01T_z2_R.png", "L": "res://terrain_links/Stage_01T_z2_L.png",
		"D": "res://terrain_links/Stage_01T_z2_D.png", "U": "res://terrain_links/Stage_01T_z2_U.png",
	},
	"res://stages/stage_01/Stage_01T_z3.png": {
		"R": "res://terrain_links/Stage_01T_z3_R.png", "L": "res://terrain_links/Stage_01T_z3_L.png",
		"D": "res://terrain_links/Stage_01T_z3_D.png", "U": "res://terrain_links/Stage_01T_z3_U.png",
	},
	"res://stages/stage_01/Stage_01T_z4.png": {
		"R": "res://terrain_links/Stage_01T_z4_R.png", "L": "res://terrain_links/Stage_01T_z4_L.png",
		"D": "res://terrain_links/Stage_01T_z4_D.png", "U": "res://terrain_links/Stage_01T_z4_U.png",
	},
	"res://stages/stage_02/Stage_02T_z1.png": {
		"R": "res://terrain_links/Stage_02T_z1_R.png", "L": "res://terrain_links/Stage_02T_z1_L.png",
		"D": "res://terrain_links/Stage_02T_z1_D.png", "U": "res://terrain_links/Stage_02T_z1_U.png",
	},
	"res://stages/stage_02/Stage_02T_z2.png": {
		"R": "res://terrain_links/Stage_02T_z2_R.png", "L": "res://terrain_links/Stage_02T_z2_L.png",
		"D": "res://terrain_links/Stage_02T_z2_D.png", "U": "res://terrain_links/Stage_02T_z2_U.png",
	},
	"res://stages/stage_02/Stage_02T_z3.png": {
		"R": "res://terrain_links/Stage_02T_z3_R.png", "L": "res://terrain_links/Stage_02T_z3_L.png",
		"D": "res://terrain_links/Stage_02T_z3_D.png", "U": "res://terrain_links/Stage_02T_z3_U.png",
	},
	"res://stages/stage_02/Stage_02T_z4.png": {
		"R": "res://terrain_links/Stage_02T_z4_R.png", "L": "res://terrain_links/Stage_02T_z4_L.png",
		"D": "res://terrain_links/Stage_02T_z4_D.png", "U": "res://terrain_links/Stage_02T_z4_U.png",
	},
	"res://stages/stage_03/Stage_03T_z1.png": {
		"R": "res://terrain_links/Stage_03T_z1_R.png", "L": "res://terrain_links/Stage_03T_z1_L.png",
		"D": "res://terrain_links/Stage_03T_z1_D.png", "U": "res://terrain_links/Stage_03T_z1_U.png",
	},
	"res://stages/stage_03/Stage_03T_z2.png": {
		"R": "res://terrain_links/Stage_03T_z2_R.png", "L": "res://terrain_links/Stage_03T_z2_L.png",
		"D": "res://terrain_links/Stage_03T_z2_D.png", "U": "res://terrain_links/Stage_03T_z2_U.png",
	},
	"res://stages/stage_03/Stage_03T_z3.png": {
		"R": "res://terrain_links/Stage_03T_z3_R.png", "L": "res://terrain_links/Stage_03T_z3_L.png",
		"D": "res://terrain_links/Stage_03T_z3_D.png", "U": "res://terrain_links/Stage_03T_z3_U.png",
	},
	"res://stages/stage_03/Stage_03T_z4.png": {
		"R": "res://terrain_links/Stage_03T_z4_R.png", "L": "res://terrain_links/Stage_03T_z4_L.png",
		"D": "res://terrain_links/Stage_03T_z4_D.png", "U": "res://terrain_links/Stage_03T_z4_U.png",
	},
	"res://stages/stage_04/Stage_04T_z1.png": {
		"R": "res://terrain_links/Stage_04T_z1_R.png", "L": "res://terrain_links/Stage_04T_z1_L.png",
		"D": "res://terrain_links/Stage_04T_z1_D.png", "U": "res://terrain_links/Stage_04T_z1_U.png",
	},
	"res://stages/stage_04/Stage_04T_z2.png": {
		"R": "res://terrain_links/Stage_04T_z2_R.png", "L": "res://terrain_links/Stage_04T_z2_L.png",
		"D": "res://terrain_links/Stage_04T_z2_D.png", "U": "res://terrain_links/Stage_04T_z2_U.png",
	},
	"res://stages/stage_04/Stage_04T_z3.png": {
		"R": "res://terrain_links/Stage_04T_z3_R.png", "L": "res://terrain_links/Stage_04T_z3_L.png",
		"D": "res://terrain_links/Stage_04T_z3_D.png", "U": "res://terrain_links/Stage_04T_z3_U.png",
	},
	"res://stages/stage_04/Stage_04T_z4.png": {
		"R": "res://terrain_links/Stage_04T_z4_R.png", "L": "res://terrain_links/Stage_04T_z4_L.png",
		"D": "res://terrain_links/Stage_04T_z4_D.png", "U": "res://terrain_links/Stage_04T_z4_U.png",
	},
	"res://stages/stage_05/Stage_05T_z1.png": {
		"R": "res://terrain_links/Stage_05T_z1_R.png", "L": "res://terrain_links/Stage_05T_z1_L.png",
		"D": "res://terrain_links/Stage_05T_z1_D.png", "U": "res://terrain_links/Stage_05T_z1_U.png",
	},
	"res://stages/stage_05/Stage_05T_z2.png": {
		"R": "res://terrain_links/Stage_05T_z2_R.png", "L": "res://terrain_links/Stage_05T_z2_L.png",
		"D": "res://terrain_links/Stage_05T_z2_D.png", "U": "res://terrain_links/Stage_05T_z2_U.png",
	},
	"res://stages/stage_05/Stage_05T_z3.png": {
		"R": "res://terrain_links/Stage_05T_z3_R.png", "L": "res://terrain_links/Stage_05T_z3_L.png",
		"D": "res://terrain_links/Stage_05T_z3_D.png", "U": "res://terrain_links/Stage_05T_z3_U.png",
	},
	"res://stages/stage_05/Stage_05T_z4.png": {
		"R": "res://terrain_links/Stage_05T_z4_R.png", "L": "res://terrain_links/Stage_05T_z4_L.png",
		"D": "res://terrain_links/Stage_05T_z4_D.png", "U": "res://terrain_links/Stage_05T_z4_U.png",
	},
	"res://stages/stage_06/Stage_06T_z1.png": {
		"R": "res://terrain_links/Stage_06T_z1_R.png", "L": "res://terrain_links/Stage_06T_z1_L.png",
		"D": "res://terrain_links/Stage_06T_z1_D.png", "U": "res://terrain_links/Stage_06T_z1_U.png",
	},
	"res://stages/stage_06/Stage_06T_z2.png": {
		"R": "res://terrain_links/Stage_06T_z2_R.png", "L": "res://terrain_links/Stage_06T_z2_L.png",
		"D": "res://terrain_links/Stage_06T_z2_D.png", "U": "res://terrain_links/Stage_06T_z2_U.png",
	},
	"res://stages/stage_06/Stage_06T_z3.png": {
		"R": "res://terrain_links/Stage_06T_z3_R.png", "L": "res://terrain_links/Stage_06T_z3_L.png",
		"D": "res://terrain_links/Stage_06T_z3_D.png", "U": "res://terrain_links/Stage_06T_z3_U.png",
	},
	"res://stages/stage_06/Stage_06T_z4.png": {
		"R": "res://terrain_links/Stage_06T_z4_R.png", "L": "res://terrain_links/Stage_06T_z4_L.png",
		"D": "res://terrain_links/Stage_06T_z4_D.png", "U": "res://terrain_links/Stage_06T_z4_U.png",
	},
	"res://stages/stage_07/Stage_07T_z1.png": {
		"R": "res://terrain_links/Stage_07T_z1_R.png", "L": "res://terrain_links/Stage_07T_z1_L.png",
		"D": "res://terrain_links/Stage_07T_z1_D.png", "U": "res://terrain_links/Stage_07T_z1_U.png",
	},
	"res://stages/stage_07/Stage_07T_z2.png": {
		"R": "res://terrain_links/Stage_07T_z2_R.png", "L": "res://terrain_links/Stage_07T_z2_L.png",
		"D": "res://terrain_links/Stage_07T_z2_D.png", "U": "res://terrain_links/Stage_07T_z2_U.png",
	},
	"res://stages/stage_07/Stage_07T_z3.png": {
		"R": "res://terrain_links/Stage_07T_z3_R.png", "L": "res://terrain_links/Stage_07T_z3_L.png",
		"D": "res://terrain_links/Stage_07T_z3_D.png", "U": "res://terrain_links/Stage_07T_z3_U.png",
	},
	"res://stages/stage_07/Stage_07T_z4.png": {
		"R": "res://terrain_links/Stage_07T_z4_R.png", "L": "res://terrain_links/Stage_07T_z4_L.png",
		"D": "res://terrain_links/Stage_07T_z4_D.png", "U": "res://terrain_links/Stage_07T_z4_U.png",
	},
	"res://stages/stage_08/Stage_08T_z1.png": {
		"R": "res://terrain_links/Stage_08T_z1_R.png", "L": "res://terrain_links/Stage_08T_z1_L.png",
		"D": "res://terrain_links/Stage_08T_z1_D.png", "U": "res://terrain_links/Stage_08T_z1_U.png",
	},
	"res://stages/stage_08/Stage_08T_z2.png": {
		"R": "res://terrain_links/Stage_08T_z2_R.png", "L": "res://terrain_links/Stage_08T_z2_L.png",
		"D": "res://terrain_links/Stage_08T_z2_D.png", "U": "res://terrain_links/Stage_08T_z2_U.png",
	},
	"res://stages/stage_08/Stage_08T_z3.png": {
		"R": "res://terrain_links/Stage_08T_z3_R.png", "L": "res://terrain_links/Stage_08T_z3_L.png",
		"D": "res://terrain_links/Stage_08T_z3_D.png", "U": "res://terrain_links/Stage_08T_z3_U.png",
	},
	"res://stages/stage_08/Stage_08T_z4.png": {
		"R": "res://terrain_links/Stage_08T_z4_R.png", "L": "res://terrain_links/Stage_08T_z4_L.png",
		"D": "res://terrain_links/Stage_08T_z4_D.png", "U": "res://terrain_links/Stage_08T_z4_U.png",
	},
	"res://stages/stage_10/Stage_10T_z1.png": {
		"R": "res://terrain_links/Stage_10T_z1_R.png", "L": "res://terrain_links/Stage_10T_z1_L.png",
		"D": "res://terrain_links/Stage_10T_z1_D.png", "U": "res://terrain_links/Stage_10T_z1_U.png",
	},
	"res://stages/stage_10/Stage_10T_z2.png": {
		"R": "res://terrain_links/Stage_10T_z2_R.png", "L": "res://terrain_links/Stage_10T_z2_L.png",
		"D": "res://terrain_links/Stage_10T_z2_D.png", "U": "res://terrain_links/Stage_10T_z2_U.png",
	},
	"res://stages/stage_11/Stage_11T_z1.png": {
		"R": "res://terrain_links/Stage_11T_z1_R.png", "L": "res://terrain_links/Stage_11T_z1_L.png",
		"D": "res://terrain_links/Stage_11T_z1_D.png", "U": "res://terrain_links/Stage_11T_z1_U.png",
	},
}

## base (res://) → rótulo legível (para o imgdebug e relatórios)
const LABELS := {
	"res://stages/stage_00/Stage_00T.png": "Introdução",
	"res://stages/stage_01/Stage_01T_z1.png": "Ignarath Z1",
	"res://stages/stage_01/Stage_01T_z2.png": "Ignarath Z2",
	"res://stages/stage_01/Stage_01T_z3.png": "Ignarath Z3",
	"res://stages/stage_01/Stage_01T_z4.png": "Ignarath Z4",
	"res://stages/stage_02/Stage_02T_z1.png": "Cryovex Z1",
	"res://stages/stage_02/Stage_02T_z2.png": "Cryovex Z2",
	"res://stages/stage_02/Stage_02T_z3.png": "Cryovex Z3",
	"res://stages/stage_02/Stage_02T_z4.png": "Cryovex Z4",
	"res://stages/stage_03/Stage_03T_z1.png": "Voltrix Z1",
	"res://stages/stage_03/Stage_03T_z2.png": "Voltrix Z2",
	"res://stages/stage_03/Stage_03T_z3.png": "Voltrix Z3",
	"res://stages/stage_03/Stage_03T_z4.png": "Voltrix Z4",
	"res://stages/stage_04/Stage_04T_z1.png": "Gravitus Z1",
	"res://stages/stage_04/Stage_04T_z2.png": "Gravitus Z2",
	"res://stages/stage_04/Stage_04T_z3.png": "Gravitus Z3",
	"res://stages/stage_04/Stage_04T_z4.png": "Gravitus Z4",
	"res://stages/stage_05/Stage_05T_z1.png": "Galerix Z1",
	"res://stages/stage_05/Stage_05T_z2.png": "Galerix Z2",
	"res://stages/stage_05/Stage_05T_z3.png": "Galerix Z3",
	"res://stages/stage_05/Stage_05T_z4.png": "Galerix Z4",
	"res://stages/stage_06/Stage_06T_z1.png": "Umbraex Z1",
	"res://stages/stage_06/Stage_06T_z2.png": "Umbraex Z2",
	"res://stages/stage_06/Stage_06T_z3.png": "Umbraex Z3",
	"res://stages/stage_06/Stage_06T_z4.png": "Umbraex Z4",
	"res://stages/stage_07/Stage_07T_z1.png": "Luxar Z1",
	"res://stages/stage_07/Stage_07T_z2.png": "Luxar Z2",
	"res://stages/stage_07/Stage_07T_z3.png": "Luxar Z3",
	"res://stages/stage_07/Stage_07T_z4.png": "Luxar Z4",
	"res://stages/stage_08/Stage_08T_z1.png": "Terragor Z1",
	"res://stages/stage_08/Stage_08T_z2.png": "Terragor Z2",
	"res://stages/stage_08/Stage_08T_z3.png": "Terragor Z3",
	"res://stages/stage_08/Stage_08T_z4.png": "Terragor Z4",
	"res://stages/stage_10/Stage_10T_z1.png": "Cidadela Z1",
	"res://stages/stage_10/Stage_10T_z2.png": "Cidadela Z2",
	"res://stages/stage_11/Stage_11T_z1.png": "Núcleo Z1",
}
