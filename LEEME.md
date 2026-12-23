# RN27 Gestión de Gasto — versión GitHub Pages + Supabase

La página vive en GitHub Pages (gratis) y los usuarios, contraseñas y gastos
se guardan en Supabase (gratis). Así varias personas la usan desde sus celulares.

## Paso 1 — Crear el proyecto en Supabase
1. Entra a https://supabase.com y crea una cuenta gratis.
2. **New project** → ponle un nombre (ej. rn27) y una contraseña de base de datos (guárdala).
3. Espera a que termine de crearse (1 o 2 minutos).

## Paso 2 — Ajustar el inicio de sesión
En **Authentication → Sign In / Providers → Email**:
- **Desactiva «Confirm email»** (muy importante, si no los usuarios nuevos no podrán entrar).
- Deja activado "Allow new users to sign up" (la app lo necesita para crear usuarios).

## Paso 3 — Crear la base de datos
1. En el menú izquierdo abre **SQL Editor → New query**.
2. Abre el archivo `supabase.sql`, copia TODO su contenido, pégalo y pulsa **Run**.
3. Debe decir "Success. No rows returned".

## Paso 4 — Conectar la página con Supabase
1. En Supabase ve a **Project Settings → API**.
2. Copia el **Project URL** y la clave **anon public**.
3. Abre `config.js` y pega ambos valores entre las comillas.
   (La clave anon es pública por diseño; la seguridad la dan las reglas del paso 3.)

## Paso 5 — Subir a GitHub y activar la página
1. Crea una cuenta en https://github.com y un repositorio nuevo (ej. `rn27`).
2. **Add file → Upload files** y sube TODO el contenido de esta carpeta
   (index.html, styles.css, app.js, config.js, supabase.sql, los dos .svg y los demás archivos). Pulsa **Commit changes**.
3. Ve a **Settings → Pages**. En "Build and deployment" elige
   **Deploy from a branch**, rama **main**, carpeta **/ (root)** y **Save**.
4. En 1 o 2 minutos tu app estará en: `https://TU-USUARIO.github.io/rn27/`

## Paso 6 — Crear el administrador
Abre el enlace de tu página **de inmediato**: la primera persona que entra crea la
cuenta de administrador. Después, en **Más → Crear usuario**, creas las cuentas de los demás
y puedes cambiar la contraseña de cualquiera.

## Cosas a tener en cuenta
- Respaldo: Supabase → Table Editor → items → Export (CSV).
- Los copiados de "fijos del mes anterior" quedan a nombre de quien los copia.
- Los usuarios se identifican internamente como usuario@gmail.com (valor EMAIL_DOMAIN de config.js). La app no envía correos. Si tienes un dominio propio con correo, puedes ponerlo ahí. No lo cambies después de crear usuarios.
- Plan gratis de Supabase: pausa el proyecto si pasa 7 días sin uso; se reactiva desde su panel.

## Salario
Después de la base de datos, ejecuta `migracion-salario.sql` (o vuelve a crear todo con `supabase.sql`). Mira `GUIA-CODIGO.md` para ubicar cada parte del código.
