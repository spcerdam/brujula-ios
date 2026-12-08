# La Brújula Sedienta (iPhone)

## 1. Compilar el .ipa (gratis, en un Mac de GitHub)

1. Crea en github.com un repositorio **privado**, por ejemplo `brujula-ios`.
2. Sube todo el contenido de esta carpeta, incluida la carpeta oculta `.github`.
   Con Git, desde PowerShell y dentro de esta carpeta:

       git init -b main
       git add .
       git commit -m "Brújula"
       git remote add origin https://github.com/TU_USUARIO/brujula-ios.git
       git push -u origin main

3. En el repositorio, pestaña **Actions** → **Compilar IPA** → abre la ejecución.
4. Cuando termine en verde, descarga **Brujula-ipa** (abajo, en *Artifacts*) y descomprímelo.

## 2. Instalar en el iPhone desde Windows

1. Instala Sideloadly (sideloadly.io). En Windows necesita iTunes e iCloud en su
   versión de escritorio (descarga web de Apple), no la de Microsoft Store.
2. Conecta el iPhone por cable y toca **Confiar**.
3. Arrastra `Brujula.ipa` a Sideloadly, escribe tu Apple ID y pulsa **Start**.
4. En el iPhone:
   - **Ajustes → Privacidad y seguridad → Modo de desarrollador** (activar y reiniciar).
   - **Ajustes → General → VPN y gestión de dispositivos** → confiar en tu Apple ID.
5. Abre **Brújula** y permite la ubicación.

## Cada 7 días

Con un Apple ID gratuito la firma vence a los 7 días. Conecta el iPhone y vuelve a
pulsar **Start** en Sideloadly con el mismo `.ipa` y el mismo Apple ID. Instalando
encima, sin borrar la app, se conservan tus lugares marcados.
