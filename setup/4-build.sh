

# Ensure snow cli has a default connection and PAT configured to push images to the registry
snow spcs image-registry login 

if [ $? -ne 0 ]; then
    echo "Failed to login to image registry"
    exit 1
fi

docker build --platform linux/amd64 -t sfsenorthamerica-cguzman-aws-us-west-2.registry.snowflakecomputing.com/sf_edw_db/utils/sf_edw_db_image_repository/oss_streamlit_analyst:latest ../app/.
if [ $? -ne 0 ]; then
    echo "Failed to build image"
    exit 1
fi  

echo "Pushing image to registry"

docker push sfsenorthamerica-cguzman-aws-us-west-2.registry.snowflakecomputing.com/sf_edw_db/utils/sf_edw_db_image_repository/oss_streamlit_analyst:latest

if [ $? -ne 0 ]; then
    echo "Failed to push image to registry"
    exit 1
fi

snow sql -q "show images in image repository sf_edw_db.utils.sf_edw_db_image_repository"

echo "Image pushed to registry"