extends RefCounted
class_name HouseholdPayrollService
## Nómina diaria con contrapartida: los pagos generan saldo del pagador negativo
## (deuda salarial) hasta que sus ventas o ingresos la compensen.

const HOUSEHOLDS = preload("res://scripts/core/household_economy_service.gd")
const FLAG_KEY := "economia_pagadores_v1"
const MAXIMO := 1000000

static func pagar_salario_diario(
	flags: Dictionary,
	personaje_id: String,
	pagador_tipo: String,
	pagador_clave: String,
	importe: int,
	region: String,
	dia: String,
	referencia: String
) -> Dictionary:
	var hogar := personaje_id.strip_edges()
	var tipo := pagador_tipo.strip_edges().to_lower()
	var pagador := pagador_clave.strip_edges().to_lower()
	var zona := region.strip_edges()
	var fecha := dia.strip_edges()
	var ref := referencia.strip_edges()
	if hogar.is_empty() or tipo.is_empty() or pagador.is_empty() or zona.is_empty() or fecha.is_empty() or ref.is_empty():
		return {"ok": false, "error": "identificador_incompleto"}
	if importe <= 0 or importe > MAXIMO:
		return {"ok": false, "error": "importe_invalido"}

	var propuesta := flags.duplicate(true)
	var economia_variant: Variant = propuesta.get(FLAG_KEY, {})
	var economia: Dictionary = economia_variant.duplicate(true) if economia_variant is Dictionary else {}
	var nominas_variant: Variant = economia.get("nominas", {})
	var nominas: Dictionary = nominas_variant.duplicate(true) if nominas_variant is Dictionary else {}
	if nominas.has(ref):
		var previa: Variant = nominas[ref]
		return {"ok": true, "duplicado": true, "nomina": previa.duplicate(true) if previa is Dictionary else {}}

	var pagadores_variant: Variant = economia.get("pagadores", {})
	var pagadores: Dictionary = pagadores_variant.duplicate(true) if pagadores_variant is Dictionary else {}
	var cuenta_pagador_id := tipo + ":" + pagador
	var cuenta_pagador_variant: Variant = pagadores.get(cuenta_pagador_id, {})
	var cuenta_pagador: Dictionary = cuenta_pagador_variant.duplicate(true) if cuenta_pagador_variant is Dictionary else {}
	# La caja nunca queda en negativo. Los pagos sin cobertura se registran
	# como deuda salarial positiva, separada del efectivo disponible.
	var saldo_pagador := maxi(0, int(cuenta_pagador.get("saldo", 0)))
	var deuda_nomina := maxi(0, int(cuenta_pagador.get("deuda_nomina", 0)))
	var saldo_legacy := int(cuenta_pagador.get("saldo", 0))
	if saldo_legacy < 0:
		deuda_nomina = mini(MAXIMO, deuda_nomina + absi(saldo_legacy))
	# Primero se liquida la deuda salarial antigua. El efectivo restante cubre
	# la jornada actual; cualquier parte no cubierta se suma a la deuda.
	var pago_deuda_anterior := mini(saldo_pagador, deuda_nomina)
	var deuda_pendiente := deuda_nomina - pago_deuda_anterior
	var saldo_tras_deuda := saldo_pagador - pago_deuda_anterior
	var pago_desde_caja := mini(saldo_tras_deuda, importe)
	var nueva_deuda := deuda_pendiente + (importe - pago_desde_caja)
	var saldo_final := saldo_tras_deuda - pago_desde_caja
	if nueva_deuda > MAXIMO:
		return {"ok": false, "error": "limite_deuda_nomina"}

	if HOUSEHOLDS.obtener_cuenta(propuesta, hogar).is_empty():
		var cuenta_creada: Dictionary = HOUSEHOLDS.configurar_cuenta(propuesta, hogar, 0)
		if not bool(cuenta_creada.get("ok", false)):
			return {"ok": false, "error": str(cuenta_creada.get("error", "cuenta_no_creada"))}
	var ingreso: Dictionary = HOUSEHOLDS.acreditar_ingreso(
		propuesta, hogar, importe, "nomina:" + cuenta_pagador_id, zona, fecha, ref
	)
	if not bool(ingreso.get("ok", false)):
		return ingreso

	var registro := {
		"id": ref,
		"personaje_game_id": hogar,
		"pagador": cuenta_pagador_id,
		"dia": fecha,
		"region": zona,
		"importe": importe,
		"saldo_pagador": saldo_final,
		"deuda_nomina": nueva_deuda,
		"deuda_anterior_pagada": pago_deuda_anterior,
		"importe_cubierto_por_caja": pago_desde_caja,
		"importe_pendiente": importe - pago_desde_caja,
		"estado": "pagada_con_deuda" if importe > pago_desde_caja else "pagada"
	}
	cuenta_pagador["saldo"] = saldo_final
	cuenta_pagador["deuda_nomina"] = nueva_deuda
	cuenta_pagador["tipo"] = tipo
	cuenta_pagador["clave"] = pagador
	cuenta_pagador["nomina_acumulada"] = int(cuenta_pagador.get("nomina_acumulada", 0)) + importe
	pagadores[cuenta_pagador_id] = cuenta_pagador
	nominas[ref] = registro
	economia["pagadores"] = pagadores
	economia["nominas"] = nominas
	propuesta[FLAG_KEY] = economia
	flags.clear()
	flags.merge(propuesta, true)
	return {"ok": true, "duplicado": false, "nomina": registro.duplicate(true)}
