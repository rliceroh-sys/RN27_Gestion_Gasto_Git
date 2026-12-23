# Guía del código — RN27 Gestión de Gasto

## Archivos y para qué sirve cada uno
| Archivo | Qué es |
|---|---|
| `index.html` | La estructura mínima de la página. Solo enlaza los demás archivos. |
| `styles.css` | **Todo el diseño**: colores, tarjetas, botones, barra inferior. |
| `app.js` | **Todo el funcionamiento**: pantallas, usuarios, gastos, salario. |
| `config.js` | Tus datos de Supabase (URL y clave). |
| `supabase.sql` | Crea la base de datos completa desde cero. |
| `migracion-*.sql` | Cambios sueltos para quien ya tenía la base creada. |
| `rn27-logo.svg`, `rn27-icono.svg` | El logo. |

## styles.css (15 secciones, cada una con título en el archivo)
1. Colores y tema claro/oscuro — aquí se cambia el color de la app
2. Base de la página
3. Tarjetas y tarjeta verde del inicio
4. Botones y campos de texto
5. Encabezado y selector de mes
6. Chips del resumen (Fijos / Diarios / Ahorrado)
7. Lista de movimientos
8. Barras de progreso y pantallas vacías
9. Barra inferior de navegación
10. Botón flotante +
11. Ventana emergente (modal)
12. Formulario de agregar movimiento
13. Pantalla de entrada (login)
14. Otros
15. Salario

## app.js (14 secciones, cada una con título en el archivo)
1. Herramientas básicas: formato de dinero, iconos, categorías
2. Logo
3. Estado de la app (S): lo que la app guarda en memoria
4. Funciones de apoyo
5. Conexión con Supabase: traduce cada acción a la base de datos
6. Arranque, sesión y actualización de datos
7. Ventana emergente (modal)
8. Pantalla principal: pestañas y mes
9. Crear administrador y entrar
10. Inicio: resumen del mes
11. Listas de fijos, diarios y ahorros
12. Agregar movimiento (botón +)
13. Más: mi cuenta y panel de administrador
14. Salario: Te queda = Salario − Fijos − Diarios − Ahorros

## Cosas que quizá quieras cambiar
- **Color principal**: `styles.css`, sección 1, variable `--ac` (y el degradado en `.hero`, sección 3).
- **Categorías**: `app.js`, sección 1, constante `CATS` (y sus íconos en `ICON`).
- **Moneda**: `app.js`, sección 1, función `fmt` (hoy es COP).
- **Dominio interno de usuarios**: `config.js`, `EMAIL_DOMAIN`.
