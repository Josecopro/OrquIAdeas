"""Sube los papers de papers_biochar.csv a Pinecone.

El indice usa el embedding integrado multilingual-e5-large: Pinecone vectoriza
el texto al subirlo y la pregunta al buscar. Asi el backend en Dart solo manda
la pregunta en espanol, sin correr ningun modelo, y la empareja con resumenes
en ingles.
"""
import csv
import os
import time
from pathlib import Path

from dotenv import load_dotenv
from pinecone import Pinecone, RateLimitError

AQUI = Path(__file__).resolve().parent
INDICE = 'biochar'
NAMESPACE = 'papers'
# Tope de registros por upsert cuando Pinecone genera los embeddings.
LOTE = 96

TEXTO = ('doi', 'titulo', 'revista', 'biomasa', 'acceso_abierto', 'licencia', 'url_pdf', 'proceso')
# Columnas con varios valores separados por '|': van como lista para poder filtrar.
LISTAS = ('categorias', 'contaminantes', 'activacion', 'temperaturas_c')


def registros(ruta=AQUI / 'papers_biochar.csv'):
    """Un registro por paper. Los que no traen resumen se saltan: el titulo solo
    no le da al modelo nada con que responder."""
    with open(ruta, newline='', encoding='utf-8') as fh:
        for fila in csv.DictReader(fh):
            # Mas de 700 palabras no es un resumen: OpenAlex a veces trae ahi la
            # bibliografia, el texto completo o un articulo de historia del arte.
            if not fila['abstract'] or len(fila['abstract'].split()) > 700:
                continue
            registro = {
                '_id': fila['openalex'].rsplit('/', 1)[-1],
                # ponytail: e5 solo vectoriza los primeros 507 tokens; un resumen
                # largo pierde el final en la busqueda (el texto se guarda entero).
                # Partirlo en trozos si eso deja papers sin encontrar.
                'chunk_text': f"{fila['titulo']}. {fila['abstract']}",
                'anio': int(fila['anio']),
                'citas': int(fila['citas'] or 0),
                'es_cafe': fila['es_cafe'] == 'si',
            }
            # Pinecone rechaza nulos: los campos vacios no se mandan.
            registro.update({k: fila[k] for k in TEXTO if fila[k]})
            registro.update({k: fila[k].split('|') for k in LISTAS if fila[k]})
            yield registro


def subir(index, lote):
    # El SDK ya reintenta los 429; si igual llega uno es el tope de tokens de
    # embedding por minuto del plan gratis, que se libera al minuto siguiente.
    for intento in range(5):
        try:
            return index.upsert_records(namespace=NAMESPACE, records=lote)
        except RateLimitError:
            if intento == 4:
                raise
            time.sleep(60)


def main():
    load_dotenv(AQUI / '.env')
    clave = os.getenv('PINECONE_API_KEY')
    assert clave, 'Falta PINECONE_API_KEY en rag_scripts/.env'

    pc = Pinecone(api_key=clave)
    if not pc.has_index(INDICE):
        print(f"Creando el índice '{INDICE}'...")
        pc.create_index_for_model(
            name=INDICE,
            cloud=os.getenv('PINECONE_CLOUD', 'aws'),
            region=os.getenv('PINECONE_REGION', 'us-east-1'),
            embed={'model': 'multilingual-e5-large', 'field_map': {'text': 'chunk_text'}},
        )
    index = pc.Index(INDICE)

    todos = list(registros())
    for i in range(0, len(todos), LOTE):
        subir(index, todos[i:i + LOTE])
        print(f'{min(i + LOTE, len(todos))}/{len(todos)} papers subidos')

    # Una pregunta como la haria un caficultor: si vuelven papers en ingles de
    # cafe y colorantes, la busqueda entre idiomas funciona. Recien subidos
    # pueden tardar unos segundos en aparecer.
    time.sleep(10)
    respuesta = index.search(
        namespace=NAMESPACE,
        top_k=5,
        inputs={'text': '¿Cómo hago carbón con cascarilla de café para quitar colorantes del agua?'},
        fields=['titulo', 'anio', 'doi'],
    )
    print('Prueba de búsqueda:')
    for hit in respuesta.result.hits:
        print(f"  {hit.score:.3f}  {hit.fields.get('anio')}  {hit.fields.get('titulo')}")


if __name__ == '__main__':
    main()
