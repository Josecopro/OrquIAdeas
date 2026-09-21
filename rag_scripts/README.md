# Ingesta del CSV a Pinecone

> **El backend todavia no usa esto.** `/chat` responde solo con DeepSeek, sin
> recuperacion de documentos. Estos scripts dejan los datos listos en Pinecone
> para cuando se conecte; nada del chat depende de que se hayan corrido.

Sube `adsorcion_carbono_db.csv` (literatura sobre remocion de contaminantes por
adsorcion con materiales carbonosos) a un indice de Pinecone, con embeddings
generados en local por `all-MiniLM-L6-v2`.

```bash
pip install -r rag_scripts/requirements.txt
cp rag_scripts/.env.example rag_scripts/.env   # y pon PINECONE_API_KEY
python rag_scripts/ingest_csv_to_pinecone.py
```

El indice se llama `cafe` y se crea solo si no existe. `PINECONE_CLOUD` y
`PINECONE_REGION` por defecto son `aws` y `us-east-1`.

## Pendientes

- El script hace `pd.read_csv(csv_path)` con los valores por defecto, pero el
  CSV esta separado por `;` y trae dos lineas de titulo antes de la cabecera.
  Hay que pasarle `sep=';'` y `skiprows=2` antes de confiar en lo que sube.
- Falta conectar la busqueda al backend: hoy nadie consulta el indice.
