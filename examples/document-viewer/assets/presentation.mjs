// Read-only presentation navigation, independent of archive parsing.
export function createPresentationViewer(host, slides) {
    if (!Array.isArray(slides) || !slides.length || slides.length > 100)
        throw new Error('Invalid presentation');
    let index = 0;
    const element = (tag, cls, text) => {
        const node = document.createElement(tag);
        node.className = cls;
        if (text !== undefined) node.textContent = text;
        return node;
    };
    const toolbar = element('div','d-flex gap-2 align-items-center mb-3');
    const previous = element('button','btn','Previous');
    const next = element('button','btn','Next');
    previous.type = next.type = 'button';
    const counter = element('span','text-secondary');
    counter.setAttribute('aria-live','polite');
    toolbar.append(previous,counter,next);
    const layout = element('div','row g-3');
    const sidebar = element('div','col-md-3');
    const list = element('div','list-group');
    sidebar.append(list);
    const main = element('div','col-md-9');
    const preview = element('article','card card-body');
    main.append(preview); layout.append(sidebar,main);
    const buttons = slides.map((slide,i)=>{
        const button = element('button','list-group-item list-group-item-action','Slide '+(i+1));
        button.type='button';
        button.onclick=()=>{index=i; render();};
        list.append(button); return button;
    });
    function render() {
        const slide=slides[index];
        preview.replaceChildren(element('h2','card-title','Slide '+(index+1)));
        for(const paragraph of slide.paragraphs)
            preview.append(element('p','text-break',paragraph));
        counter.textContent=(index+1)+' / '+slides.length;
        previous.disabled=index===0; next.disabled=index===slides.length-1;
        buttons.forEach((b,i)=>{
            b.classList.toggle('active',i===index);
            if(i===index) b.setAttribute('aria-current','true');
            else b.removeAttribute('aria-current');
        });
    }
    previous.onclick=()=>{if(index>0){--index;render();}};
    next.onclick=()=>{if(index+1<slides.length){++index;render();}};
    host.replaceChildren(toolbar,layout);
    render();
    return {get page(){return index+1;}, get count(){return slides.length;}};
}
