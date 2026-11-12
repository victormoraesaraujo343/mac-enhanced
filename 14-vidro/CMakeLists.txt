cmake_minimum_required(VERSION 3.20)
project(vidro LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
find_package(Qt6 REQUIRED COMPONENTS Quick Gui DBus)
find_package(KF6WindowSystem REQUIRED)
qt_standard_project_setup(REQUIRES 6.5)

# Tema.qml é singleton: Tema.corpo, Tema.texto... em qualquer peça que importe o módulo
set_source_files_properties(Tema.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

# import org.redrix.vidro  ->  AreaDeVidro { raio: 32 }
qt_add_qml_module(vidro
    URI org.redrix.vidro
    VERSION 1.0
    PLUGIN_TARGET vidro
    SOURCES vidro.h vidro.cpp menudbus.h menudbus.cpp
    QML_FILES Icone.qml Squircle.qml Borda.qml Tema.qml Puxador.qml
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/org/redrix/vidro
)
target_link_libraries(vidro PRIVATE Qt6::Quick Qt6::Gui Qt6::DBus KF6::WindowSystem)
