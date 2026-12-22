(() => {
  "use strict";
  // Coordinate-only handwritten marks. No timing, pressure, device IDs or storage.
  class SignaturePad {
    constructor(canvas, onChange = () => {}) {
      if (!Number.isInteger(canvas.width) || !Number.isInteger(canvas.height) ||
          canvas.width < 1 || canvas.height < 1 || canvas.width > 4096 || canvas.height > 4096)
        throw new Error("Invalid signature canvas dimensions");
      this.canvas = canvas;
      this.ctx = canvas.getContext("2d");
      if (!this.ctx) throw new Error("Canvas rendering unavailable");
      this.onChange = onChange;
      this.strokes = [];
      this.total = 0;
      this.active = null;
      canvas.addEventListener("pointerdown", e => this.start(e));
      canvas.addEventListener("pointermove", e => this.move(e));
      canvas.addEventListener("pointerup", e => this.finish(e));
      canvas.addEventListener("pointercancel", e => this.cancel(e));
      canvas.addEventListener("lostpointercapture", e => this.cancel(e));
      this.redraw();
    }
    start(e) {
      if (this.active || e.button !== 0 || this.strokes.length >= 64 || this.total >= 8192) return;
      const point = this.point(e);
      if (!point) return;
      try { this.canvas.setPointerCapture(e.pointerId); } catch { return; }
      this.active = { id: e.pointerId, points: [] };
      this.strokes.push(this.active.points);
      this.add(point);
      e.preventDefault();
      this.onChange();
    }
    point(e) {
      const r = this.canvas.getBoundingClientRect();
      if (!(r.width > 0 && r.height > 0) || !Number.isFinite(e.clientX) || !Number.isFinite(e.clientY)) return null;
      return [
        Math.round(Math.max(0, Math.min(this.canvas.width, (e.clientX-r.left)*this.canvas.width/r.width))),
        Math.round(Math.max(0, Math.min(this.canvas.height, (e.clientY-r.top)*this.canvas.height/r.height)))
      ];
    }
    add(point) {
      if (!point || this.total >= 8192) return;
      const points = this.active.points;
      const previous = points[points.length-1];
      if (previous && previous[0] === point[0] && previous[1] === point[1]) return;
      points.push(point);
      ++this.total;
      this.drawPoint(point, previous);
    }
    move(e) {
      if (this.active?.id !== e.pointerId) return;
      this.add(this.point(e));
      e.preventDefault();
    }
    finish(e) {
      if (this.active?.id !== e.pointerId) return;
      this.add(this.point(e));
      this.active = null;
      this.onChange();
    }
    cancel(e) {
      if (this.active?.id !== e.pointerId) return;
      this.total -= this.active.points.length;
      this.strokes.pop();
      this.active = null;
      this.redraw();
      this.onChange();
    }
    drawPoint(point, previous) {
      const c = this.ctx;
      c.strokeStyle = c.fillStyle = "#182433";
      c.lineWidth = 2;
      c.lineCap = c.lineJoin = "round";
      c.beginPath();
      if (previous) { c.moveTo(...previous); c.lineTo(...point); c.stroke(); }
      else { c.arc(...point, 1, 0, Math.PI*2); c.fill(); }
    }
    redraw() {
      this.ctx.clearRect(0,0,this.canvas.width,this.canvas.height);
      for (const stroke of this.strokes)
        stroke.forEach((point,i) => this.drawPoint(point, stroke[i-1]));
    }
    undo() {
      if (this.active || !this.strokes.length) return false;
      this.total -= this.strokes.pop().length;
      this.redraw();
      this.onChange();
      return true;
    }
    clear() {
      const active = this.active;
      this.active = null;
      this.strokes = [];
      this.total = 0;
      if (active && this.canvas.hasPointerCapture(active.id))
        this.canvas.releasePointerCapture(active.id);
      this.redraw();
      this.onChange();
    }
    get ready() { return !this.active && this.total > 0; }
    snapshot() {
      if (!this.ready) throw new Error("Complete a handwritten mark first");
      return {schemaVersion:1,width:this.canvas.width,height:this.canvas.height,
              strokes:this.strokes.map(stroke => stroke.map(point => point.slice()))};
    }
    toJson() { return JSON.stringify(this.snapshot()); }
    pngBlob() {
      if (!this.ready) return Promise.reject(new Error("Complete a handwritten mark first"));
      return new Promise((resolve,reject) => this.canvas.toBlob(
        blob => blob ? resolve(blob) : reject(new Error("PNG export failed")), "image/png"));
    }
  }
  globalThis.VibeSignaturePad = SignaturePad;
})();
