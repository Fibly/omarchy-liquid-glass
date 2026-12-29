import QtQuick

Canvas {
    id: bloom
    required property color tint
    onTintChanged: requestPaint()
    onPaint: {
        const ctx=getContext("2d")
        ctx.reset()
        ctx.scale(width/2,height/2); ctx.translate(1,1)
        const g=ctx.createRadialGradient(0,0,0,0,0,1)
        g.addColorStop(0,Qt.rgba(tint.r,tint.g,tint.b,.88))
        g.addColorStop(.45,Qt.rgba(tint.r,tint.g,tint.b,.40))
        g.addColorStop(.80,Qt.rgba(tint.r,tint.g,tint.b,.06))
        g.addColorStop(1,Qt.rgba(tint.r,tint.g,tint.b,0))
        ctx.fillStyle=g
        ctx.fillRect(-1,-1,2,2)
    }
}
