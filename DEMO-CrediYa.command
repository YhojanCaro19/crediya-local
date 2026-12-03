#!/bin/bash
# Doble clic: demo guiada de CrediYa. Cada paso espera ENTER y te dice QUÉ DECIR.
cd "$(dirname "$0")"
AUTH=http://localhost:8090; SOL=http://localhost:8091; SUF=$(date +%s)
V='\033[1;32m'; A='\033[1;33m'; C='\033[1;36m'; N='\033[0m'

paso() { echo; echo -e "${C}════════ $1 ════════${N}"; }
decir() { echo -e "${A}🗣  DI: $1${N}"; }
enter() { read -p "👉 ENTER para ejecutar..." _; }
post() { curl -s -w "\n   ⇒ HTTP %{http_code}\n" -X POST "$1" -H "Content-Type: application/json" ${3:+-H "Authorization: Bearer $3"} -d "$2" | tee /tmp/crediya_demo.json | python3 -c "
import sys,json
t=sys.stdin.read(); cuerpo,cod=t.rsplit('\n   ⇒',1)
try: print(json.dumps(json.loads(cuerpo),indent=2,ensure_ascii=False)[:1500])
except Exception: print(cuerpo)
print('   ⇒'+cod)"; }
get() { curl -s -w "\n   ⇒ HTTP %{http_code}\n" "$1" ${2:+-H "Authorization: Bearer $2"} | python3 -c "
import sys,json
t=sys.stdin.read(); cuerpo,cod=t.rsplit('\n   ⇒',1)
try: print(json.dumps(json.loads(cuerpo),indent=2,ensure_ascii=False)[:1800])
except Exception: print(cuerpo)
print('   ⇒'+cod)"; }
token() { python3 -c "import json;print(json.loads(open('/tmp/crediya_demo.json').read().rsplit(chr(10)+'   ⇒',1)[0])['token'])"; }

clear; echo -e "${V}CrediYa · Demo de las HU 1 a 5${N}"

paso "HU-5 · Levantar todo con UN comando"
decir "Cada microservicio tiene su Dockerfile y con docker compose levanto los 2 microservicios y sus 2 bases de datos PostgreSQL en una misma red."
enter
docker compose up -d --build
echo "Esperando a que estén saludables (health check)..."
for i in $(seq 1 60); do docker compose ps --format '{{.Service}}={{.Health}}' | grep -q "solicitudes=healthy" && docker compose ps --format '{{.Service}}={{.Health}}' | grep -q "autenticacion=healthy" && break; sleep 3; done
docker compose ps --format 'table {{.Service}}\t{{.Status}}\t{{.Ports}}'
decir "Los 4 contenedores están healthy. SOLICITUDES llama a AUTENTICACION por el nombre del servicio: http://autenticacion:8080."

paso "Documentación Swagger"
decir "Cada API está documentada con OpenAPI/Swagger. Abran estos links:"
echo "   $AUTH/swagger-ui.html"
echo "   $SOL/swagger-ui.html"
enter

paso "HU-3 · Login (correo y clave → token JWT)"
decir "El login es con correo y clave. Si es correcto devuelve un JWT firmado con el rol y el documento del usuario."
enter
post $AUTH/api/v1/login '{"correo_electronico":"admin@crediya.com","clave":"Admin123*"}'; ADMIN=$(token)
decir "Con clave incorrecta responde 401. Los intentos son ilimitados, como pide la HU."
enter
post $AUTH/api/v1/login '{"correo_electronico":"admin@crediya.com","clave":"equivocada"}'

paso "HU-1 · Registrar usuarios (solo ADMIN o ASESOR)"
decir "Sin token no se puede registrar: 401."
enter
post $AUTH/api/v1/usuarios '{"nombres":"X"}'
decir "El ADMIN crea un ASESOR. Responde 201 Created y nunca devuelve la clave."
enter
post $AUTH/api/v1/usuarios '{"nombres":"Ana","apellidos":"Lopez","correo_electronico":"asesor'$SUF'@crediya.com","documento_identidad":"7'$SUF'","salario_base":4000000,"clave":"Asesor123*","rol":"ASESOR"}' "$ADMIN"
post $AUTH/api/v1/login '{"correo_electronico":"asesor'$SUF'@crediya.com","clave":"Asesor123*"}' >/dev/null; ASESOR=$(token)
decir "Ahora el ASESOR registra un CLIENTE con todos sus datos: nombres y apellidos separados, fecha de nacimiento, dirección, teléfono, correo y salario."
enter
post $AUTH/api/v1/usuarios '{"nombres":"Juan","apellidos":"Perez","fecha_nacimiento":"1995-04-20","direccion":"Calle 10 # 20-30","telefono":"3001234567","correo_electronico":"juan'$SUF'@correo.com","documento_identidad":"1'$SUF'","salario_base":3500000,"clave":"Cliente123*"}' "$ASESOR"
decir "Validaciones: campos vacíos, salario fuera de 0 a 15 millones y correo inválido devuelven 400 con la lista de errores."
enter
post $AUTH/api/v1/usuarios '{"nombres":"","apellidos":"","correo_electronico":"no-es-correo","documento_identidad":"5'$SUF'","salario_base":20000000,"clave":"Cliente123*"}' "$ADMIN"
decir "Correo repetido: 409 Conflict."
enter
post $AUTH/api/v1/usuarios '{"nombres":"Otro","apellidos":"Juan","correo_electronico":"juan'$SUF'@correo.com","documento_identidad":"4'$SUF'","salario_base":1000000,"clave":"Cliente123*"}' "$ADMIN"
decir "Y un ASESOR no puede crear un ADMIN: 403 Forbidden."
enter
post $AUTH/api/v1/usuarios '{"nombres":"Malo","apellidos":"Malo","correo_electronico":"malo'$SUF'@c.com","documento_identidad":"3'$SUF'","salario_base":1,"clave":"Cliente123*","rol":"ADMIN"}' "$ASESOR"

paso "HU-2 · Registrar solicitud de préstamo (solo CLIENTE)"
post $AUTH/api/v1/login '{"correo_electronico":"juan'$SUF'@correo.com","clave":"Cliente123*"}' >/dev/null; CLIENTE=$(token)
decir "El cliente inicia sesión y envía su solicitud con documento, monto, plazo y tipo de préstamo. Queda en 'Pendiente de revisión'."
enter
post $SOL/api/v1/solicitud '{"documento_identidad":"1'$SUF'","monto":5000000,"plazo":24,"id_tipo_prestamo":1}' "$CLIENTE"
decir "Si el tipo de préstamo no existe: 400."
enter
post $SOL/api/v1/solicitud '{"documento_identidad":"1'$SUF'","monto":5000000,"plazo":24,"id_tipo_prestamo":99}' "$CLIENTE"
decir "Solo puede pedir préstamos a su propio nombre: con otro documento responde 403."
enter
post $SOL/api/v1/solicitud '{"documento_identidad":"123456789","monto":5000000,"plazo":24,"id_tipo_prestamo":1}' "$CLIENTE"

paso "HU-4 · Listado para revisión manual (solo ASESOR)"
decir "El asesor ve una lista paginada y filtrable. Nombre y salario se piden al microservicio AUTENTICACION, y la deuda mensual se calcula con la fórmula de amortización."
enter
get "$SOL/api/v1/solicitud?pagina=0&tamano=3&email=juan$SUF@correo.com" "$ASESOR"
decir "Un cliente no puede ver este listado: 403."
enter
get "$SOL/api/v1/solicitud" "$CLIENTE"

paso "Logs de traza"
decir "Cada petición tiene un X-Trace-Id y queda registrado su método, ruta, estado y tiempo."
enter
docker compose logs --tail 8 solicitudes | cut -c1-200

paso "HU-5 · Persistencia después de reiniciar"
decir "Reinicio los contenedores y los datos siguen ahí, porque están en volúmenes de Docker."
enter
docker compose restart autenticacion solicitudes
for i in $(seq 1 40); do docker compose ps --format '{{.Service}}={{.Health}}' | grep -q "solicitudes=healthy" && docker compose ps --format '{{.Service}}={{.Health}}' | grep -q "autenticacion=healthy" && break; sleep 3; done
COD=$(curl -s -o /dev/null -w "%{http_code}" -X POST $AUTH/api/v1/login -H "Content-Type: application/json" -d '{"correo_electronico":"juan'$SUF'@correo.com","clave":"Cliente123*"}')
if [ "$COD" == "200" ]; then echo -e "${V}   Login del cliente creado ANTES del reinicio: HTTP 200 ✅ (los datos persistieron)${N}"
else echo "   ❌ Login después del reinicio respondió HTTP $COD"; fi

paso "Pruebas unitarias y cobertura"
decir "Cada microservicio tiene pruebas con JUnit 5, Mockito y StepVerifier, y una cobertura de cerca del 99% medida con JaCoCo."
echo "   Reporte: crediya-autenticacion/build/reports/jacoco/test/html/index.html"
echo "   Reporte: crediya-solicitudes/build/reports/jacoco/test/html/index.html"
echo; echo -e "${V}🎉 Fin de la demo${N}"; read -p "ENTER para cerrar (los contenedores quedan encendidos)." _
