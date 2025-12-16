FROM python:3.11


# Copy the packages file into the build
WORKDIR /app
COPY ./requirements.txt /app/requirements.txt

# run the install using the packages manifest file
RUN pip install -r requirements.txt


COPY ./chat_app.py /app/chat_app.py
ENV SF_DB="SF_EDW_DB"
ENV SF_SCHEMA="CURATED"
ENV SF_WAREHOUSE="COMPUTE_WH"

# Open port 8501
EXPOSE 8501

# When the container launches run the flask app
CMD ["streamlit", "run", "chat_app.py"]