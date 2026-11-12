// App "camera": espelho da câmera (a imagem invertida, como num espelho). A câmera só liga com a
// página aberta (o Loader desfaz tudo ao fechar). Precisa do backend GStreamer do Qt Multimedia
// (qt6-multimedia-gstreamer; QT_MEDIA_BACKEND=gstreamer no ilha.service), que enxerga o libcamera.
import QtQuick
import QtQuick.Controls
import QtMultimedia
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro
import "../comum"

Item {
    id: pagina
    property var ilha: null
    MediaDevices { id: dispositivos }
    CaptureSession {
        camera: Camera { id: camera; cameraDevice: dispositivos.defaultVideoInput; active: true }
        videoOutput: saida
    }
    Squircle {
        anchors.fill: parent; radius: 16; color: "#0d0d0f"; clip: true
        VideoOutput {
            id: saida
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
            transform: Scale { origin.x: saida.width / 2; xScale: -1 }   // espelho
        }
        Text {
            visible: dispositivos.videoInputs.length === 0 || camera.error !== Camera.NoError
            anchors.centerIn: parent; color: ilha.secundario; font.pixelSize: Tema.corpo
            text: dispositivos.videoInputs.length === 0 ? "Nenhuma câmera" : camera.errorString
        }
    }
}
