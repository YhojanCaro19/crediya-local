#!/bin/bash
# Prueba de punta a punta de las HU 1 a 5 contra los contenedores levantados con docker compose.
AUTH=${AUTH:-http://localhost:8090}
SOL=${SOL:-http://localhost:8091}
SUF=$(date +%s)
OK=0; FALLOS=0

verificar() { # nombre, codigo_esperado, codigo_obtenido
  if [ "$2" == "$3" ]; then echo "  ✅ $1 -> $3"; OK=$((OK+1)); else echo "  ❌ $1 -> esperado $2, obtenido $3"; FALLOS=$((FALLOS+1)); fi
}
llamar() { # metodo, url, token, body  -> imprime codigo y guarda cuerpo en /tmp/crediya_resp.json
  local args=(-s -o /tmp/crediya_resp.json -w "%{http_code}" -X "$1" "$2" -H "Content-Type: application/json")
  [ -n "$3" ] && args+=(-H "Authorization: Bearer $3")
  [ -n "$4" ] && args+=(-d "$4")
  curl "${args[@]}"
}
token_de() { python3 -c "import json;print(json.load(open('/tmp/crediya_resp.json'))['token'])"; }

echo "== HU-3 Login =="
verificar "Login admin correcto" 200 "$(llamar POST $AUTH/api/v1/login '' '{"correo_electronico":"admin@crediya.com","clave":"Admin123*"}')"
ADMIN=$(token_de)
verificar "Login con clave incorrecta" 401 "$(llamar POST $AUTH/api/v1/login '' '{"correo_electronico":"admin@crediya.com","clave":"mala"}')"
verificar "Intentos ilimitados (otra vez)" 401 "$(llamar POST $AUTH/api/v1/login '' '{"correo_electronico":"admin@crediya.com","clave":"mala"}')"

echo "== HU-1 Registrar usuarios =="
verificar "Registrar sin token" 401 "$(llamar POST $AUTH/api/v1/usuarios '' '{}')"
verificar "Admin crea ASESOR" 201 "$(llamar POST $AUTH/api/v1/usuarios $ADMIN '{"nombres":"Ana","apellidos":"Lopez","correo_electronico":"asesor'$SUF'@crediya.com","documento_identidad":"7'$SUF'","salario_base":4000000,"clave":"Asesor123*","rol":"ASESOR"}')"
llamar POST $AUTH/api/v1/login '' '{"correo_electronico":"asesor'$SUF'@crediya.com","clave":"Asesor123*"}' >/dev/null; ASESOR=$(token_de)
verificar "Asesor crea CLIENTE" 201 "$(llamar POST $AUTH/api/v1/usuarios $ASESOR '{"nombres":"Juan","apellidos":"Perez","fecha_nacimiento":"1995-04-20","direccion":"Calle 10","telefono":"3001234567","correo_electronico":"juan'$SUF'@correo.com","documento_identidad":"1'$SUF'","salario_base":3500000,"clave":"Cliente123*"}')"
verificar "Correo repetido" 409 "$(llamar POST $AUTH/api/v1/usuarios $ADMIN '{"nombres":"X","apellidos":"Y","correo_electronico":"juan'$SUF'@correo.com","documento_identidad":"9'$SUF'","salario_base":1,"clave":"Cliente123*"}')"
verificar "Campos vacios" 400 "$(llamar POST $AUTH/api/v1/usuarios $ADMIN '{"nombres":"","apellidos":null,"clave":"Cliente123*"}')"
verificar "Salario > 15.000.000" 400 "$(llamar POST $AUTH/api/v1/usuarios $ADMIN '{"nombres":"X","apellidos":"Y","correo_electronico":"x'$SUF'@c.com","documento_identidad":"8'$SUF'","salario_base":20000000,"clave":"Cliente123*"}')"
verificar "Email con formato invalido" 400 "$(llamar POST $AUTH/api/v1/usuarios $ADMIN '{"nombres":"X","apellidos":"Y","correo_electronico":"no-es-email","documento_identidad":"8'$SUF'","salario_base":1,"clave":"Cliente123*"}')"
verificar "JSON mal formado" 400 "$(llamar POST $AUTH/api/v1/usuarios $ADMIN '{esto no es json')"
verificar "Asesor NO puede crear ADMIN" 403 "$(llamar POST $AUTH/api/v1/usuarios $ASESOR '{"nombres":"X","apellidos":"Y","correo_electronico":"y'$SUF'@c.com","documento_identidad":"6'$SUF'","salario_base":1,"clave":"Cliente123*","rol":"ADMIN"}')"
llamar POST $AUTH/api/v1/login '' '{"correo_electronico":"juan'$SUF'@correo.com","clave":"Cliente123*"}' >/dev/null; CLIENTE=$(token_de)
verificar "CLIENTE no puede registrar usuarios" 403 "$(llamar POST $AUTH/api/v1/usuarios $CLIENTE '{}')"

echo "== HU-2 Registrar solicitud =="
verificar "Cliente crea su solicitud" 201 "$(llamar POST $SOL/api/v1/solicitud $CLIENTE '{"documento_identidad":"1'$SUF'","monto":5000000,"plazo":24,"id_tipo_prestamo":1}')"
python3 -c "import json;d=json.load(open('/tmp/crediya_resp.json'));print('     estado inicial:',d['estado'])"
verificar "Tipo de prestamo inexistente" 400 "$(llamar POST $SOL/api/v1/solicitud $CLIENTE '{"documento_identidad":"1'$SUF'","monto":5000000,"plazo":24,"id_tipo_prestamo":99}')"
verificar "Monto fuera del rango del tipo" 400 "$(llamar POST $SOL/api/v1/solicitud $CLIENTE '{"documento_identidad":"1'$SUF'","monto":100,"plazo":24,"id_tipo_prestamo":1}')"
verificar "Solicitud a nombre de OTRA persona" 403 "$(llamar POST $SOL/api/v1/solicitud $CLIENTE '{"documento_identidad":"123456789","monto":5000000,"plazo":24,"id_tipo_prestamo":1}')"
verificar "Asesor NO puede crear solicitudes" 403 "$(llamar POST $SOL/api/v1/solicitud $ASESOR '{}')"
verificar "Sin token" 401 "$(llamar POST $SOL/api/v1/solicitud '' '{}')"

echo "== HU-4 Listado para revision =="
verificar "Asesor lista solicitudes" 200 "$(llamar GET "$SOL/api/v1/solicitud?pagina=0&tamano=5&email=juan$SUF@correo.com" $ASESOR)"
python3 -c "import json;d=json.load(open('/tmp/crediya_resp.json'));print('     total:',d['total_elementos'],'| primera fila:',json.dumps(d['contenido'][0],ensure_ascii=False))"
verificar "Filtro por estado RECHAZADA" 200 "$(llamar GET "$SOL/api/v1/solicitud?estado=RECHAZADA" $ASESOR)"
verificar "Estado no permitido (APROBADA)" 400 "$(llamar GET "$SOL/api/v1/solicitud?estado=APROBADA" $ASESOR)"
verificar "Cliente NO puede ver el listado" 403 "$(llamar GET $SOL/api/v1/solicitud $CLIENTE)"

echo "== HU-5 / Documentacion / Salud =="
verificar "Swagger AUTENTICACION" 200 "$(llamar GET $AUTH/v3/api-docs)"
verificar "Swagger SOLICITUDES" 200 "$(llamar GET $SOL/v3/api-docs)"
verificar "Health AUTENTICACION" 200 "$(llamar GET $AUTH/actuator/health)"
verificar "Health SOLICITUDES" 200 "$(llamar GET $SOL/actuator/health)"

echo; echo "RESULTADO: $OK correctas, $FALLOS fallidas"
[ $FALLOS -eq 0 ]
