# Ingesta de papers a Pinecone

> **El backend todavia no usa esto.** `/chat` responde solo con DeepSeek, sin
> recuperacion de documentos. Esto deja los papers listos en Pinecone para
> cuando se conecte; nada del chat depende de que se haya corrido.

Sube `papers_biochar.csv` al indice `biochar` de Pinecone (namespace
`papers`), un registro por paper con titulo y resumen.

```bash
pip install -r rag_scripts/requirements.txt
cp rag_scripts/.env.example rag_scripts/.env   # y pon PINECONE_API_KEY
python rag_scripts/ingest_csv_to_pinecone.py
```

El indice se crea solo si no existe. Volver a correr el script no duplica
nada: cada paper se sube con su id de OpenAlex y se sobrescribe.

## Por que embedding integrado

El indice usa `multilingual-e5-large` dentro de Pinecone: Pinecone vectoriza
los resumenes al subirlos y la pregunta al buscar. El backend en Dart no
puede correr un modelo de embeddings, y DeepSeek no tiene endpoint para eso;
asi le basta con mandar la pregunta en texto. El modelo es multilingue porque
el caficultor pregunta en espanol y los papers estan en ingles.

## El CSV

`papers_biochar.csv` son 7.329 articulos experimentales (2012-2026, sin
revisiones) sobre biochar y carbon activado para quitar farmacos, colorantes,
fenoles, pesticidas y metales del agua, mas filtros de columna y hornos de
bajo costo. Salieron de OpenAlex el 2026-10-22; todos tienen id de OpenAlex y
casi todos DOI.

Solo se suben los 3.968 que traen resumen. Las columnas `categorias`,
`biomasa`, `activacion`, `temperaturas_c` y `proceso` las saco un script por
palabras clave: sirven para filtrar, pero tienen errores (cerca de 1 en 20).
`proceso = degradacion` marca los que usan persulfato o Fenton, que no se
pueden hacer en una finca.

`adsorcion_carbono_db.csv` (en la raiz) ya no se sube: 38 de sus 60 filas no
citan el paper original y ninguna trae DOI.

## Pendientes

- Conectar la busqueda al backend: hoy nadie consulta el indice.
- El indice viejo `cafe` (all-MiniLM-L6-v2, 384 dimensiones) quedo sin uso; se
  puede borrar desde la consola de Pinecone.
