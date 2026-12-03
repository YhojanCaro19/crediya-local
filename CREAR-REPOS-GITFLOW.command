#!/bin/bash
# Doble clic: crea los 3 repositorios de CrediYa con ramas GitFlow (una rama feature por HU).
# Los commits quedan a TU nombre (tu configuración de git). Al final pregunta si quieres subirlos a GitHub.
cd "$(dirname "$0")"
RAIZ=$(pwd)

pausa() { echo; read -p "👉 Presiona ENTER para continuar..." _; echo; }

feature() { # rama, mensaje, rutas...
  local rama=$1 msg=$2; shift 2
  git checkout -q -b "$rama" develop
  git add -- "$@" 2>/dev/null
  git commit -q -m "$msg"
  git checkout -q develop
  git merge -q --no-ff "$rama" -m "Merge branch '$rama' into develop"
  echo "   ✔ $rama"
}

release() {
  git checkout -q -b release/1.0.0 develop
  git add -A && git commit -q -m "chore: preparar release 1.0.0" >/dev/null 2>&1
  git checkout -q main
  git merge -q --no-ff release/1.0.0 -m "Merge branch 'release/1.0.0' into main"
  git tag -a v1.0.0 -m "Version 1.0.0"
  git checkout -q develop && git merge -q main
  echo "   ✔ release/1.0.0 → main (tag v1.0.0)"
}

echo "=============================================="
echo "  CrediYa · Crear repositorios con GitFlow"
echo "=============================================="
echo "Usuario de git: $(git config user.name) <$(git config user.email)>"
pausa

# ---------------- AUTENTICACION ----------------
cd "$RAIZ/crediya-autenticacion"
if [ -d .git ]; then echo "⚠️  crediya-autenticacion ya tiene git, lo salto."; else
echo "📦 crediya-autenticacion"
git init -q -b main
J=src/main/java/co/com/crediya/autenticacion; T=src/test/java/co/com/crediya/autenticacion
git add .gitignore README.md build.gradle settings.gradle gradlew gradlew.bat gradle $J/AutenticacionApplication.java src/main/resources/application.yml
git commit -q -m "chore: estructura inicial del microservicio AUTENTICACION"
git checkout -q -b develop
feature feature/HU-1-registrar-usuarios "feat(HU-1): registrar usuarios con validaciones y persistencia transaccional" \
  $J/domain $J/application/usecase/RegistrarUsuarioService.java $J/application/usecase/ConsultarUsuariosService.java \
  $J/infrastructure/adapter/out/persistence $J/infrastructure/adapter/out/security/BCryptCifradoClaveAdapter.java \
  $J/infrastructure/adapter/in/web/UsuarioController.java $J/infrastructure/adapter/in/web/ManejadorGlobalExcepciones.java \
  $J/infrastructure/adapter/in/web/dto/RegistrarUsuarioRequest.java $J/infrastructure/adapter/in/web/dto/UsuarioResponse.java \
  $J/infrastructure/adapter/in/web/dto/ErrorResponse.java $J/infrastructure/config/TrazaWebFilter.java \
  $J/infrastructure/config/OpenApiConfig.java src/main/resources/schema.sql \
  $T/TestData.java $T/domain $T/application/RegistrarUsuarioServiceTest.java $T/application/ConsultarUsuariosServiceTest.java
feature feature/HU-3-autenticacion-jwt "feat(HU-3): login con JWT y permisos por rol" \
  $J/application $J/infrastructure $T
feature feature/HU-5-contenerizacion "feat(HU-5): Dockerfile multi-etapa e integracion continua" \
  Dockerfile .dockerignore .github
release
fi

# ---------------- SOLICITUDES ----------------
cd "$RAIZ/crediya-solicitudes"
if [ -d .git ]; then echo "⚠️  crediya-solicitudes ya tiene git, lo salto."; else
echo "📦 crediya-solicitudes"
git init -q -b main
J=src/main/java/co/com/crediya/solicitudes; T=src/test/java/co/com/crediya/solicitudes
git add .gitignore README.md build.gradle settings.gradle gradlew gradlew.bat gradle $J/SolicitudesApplication.java src/main/resources/application.yml
git commit -q -m "chore: estructura inicial del microservicio SOLICITUDES"
git checkout -q -b develop
feature feature/HU-2-registrar-solicitud "feat(HU-2): registrar solicitud de prestamo en estado Pendiente de revision" \
  $J/domain $J/application/usecase/RegistrarSolicitudService.java $J/application/usecase/ConsultarTiposPrestamoService.java \
  $J/infrastructure/adapter/out/persistence $J/infrastructure/adapter/in/web/dto $J/infrastructure/adapter/in/web/TipoPrestamoController.java \
  $J/infrastructure/adapter/in/web/ManejadorGlobalExcepciones.java $J/infrastructure/config/TrazaWebFilter.java \
  $J/infrastructure/config/OpenApiConfig.java src/main/resources/schema.sql \
  $T/TestData.java $T/domain $T/application/RegistrarSolicitudServiceTest.java
feature feature/HU-3-seguridad-solicitudes "feat(HU-3): validar token JWT y rol CLIENTE al crear solicitudes" \
  $J/infrastructure/security $J/infrastructure/config/SecurityConfig.java $T/infrastructure/SeguridadTest.java
feature feature/HU-4-listado-revision "feat(HU-4): listado paginado y filtrable para revision manual" \
  $J/application $J/infrastructure $T
feature feature/HU-5-contenerizacion "feat(HU-5): Dockerfile multi-etapa e integracion continua" \
  Dockerfile .dockerignore .github
release
fi

# ---------------- ORQUESTACION LOCAL ----------------
cd "$RAIZ"
if [ -d .git ]; then echo "⚠️  La carpeta raiz ya tiene git, la salto."; else
echo "📦 crediya-local (docker-compose)"
git init -q -b main
git add .gitignore README.md && git commit -q -m "chore: documentacion general de CrediYa"
git checkout -q -b develop
feature feature/HU-5-docker-compose "feat(HU-5): docker-compose con microservicios, bases de datos y red" \
  docker-compose.yml .env.example scripts *.command
release
fi

echo; echo "✅ Repositorios creados. Ramas de cada uno:"
for d in crediya-autenticacion crediya-solicitudes .; do echo "--- $d"; git -C "$RAIZ/$d" branch --format='   %(refname:short)'; done

echo
read -p "¿Subirlos a TU GitHub como repositorios PRIVADOS? (s/n): " R
if [ "$R" == "s" ]; then
  for par in "crediya-autenticacion:crediya-autenticacion" "crediya-solicitudes:crediya-solicitudes" ".:crediya-local"; do
    dir=${par%%:*}; nombre=${par##*:}
    cd "$RAIZ/$dir"
    gh repo create "$nombre" --private --source=. --remote=origin >/dev/null && git push -q --all origin && git push -q --tags origin \
      && echo "   ☁️  $nombre subido" || echo "   ❌ No se pudo subir $nombre (¿ya existe en tu GitHub?)"
  done
fi
echo; read -p "Listo. Presiona ENTER para cerrar." _
