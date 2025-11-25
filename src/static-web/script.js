class URLFactory {
    constructor() {
        this.urlInput = document.getElementById('urlInput');
        this.processBtn = document.getElementById('processBtn');
        this.urlPackage = document.getElementById('urlPackage');
        this.shortPackage = document.getElementById('shortPackage');
        this.machine = document.getElementById('machine');
        this.result = document.getElementById('result');
        this.urlText = document.getElementById('urlText');
        this.shortText = document.getElementById('shortText');
        this.finalUrl = document.getElementById('finalUrl');
        this.copyBtn = document.getElementById('copyBtn');
        
        this.init();
    }
    
    init() {
        this.processBtn.addEventListener('click', () => this.processURL());
        this.urlInput.addEventListener('keypress', (e) => {
            if (e.key === 'Enter') this.processURL();
        });
        this.copyBtn.addEventListener('click', () => this.copyToClipboard());
        this.urlInput.addEventListener('input', () => this.clearError());
    }
    
    async processURL() {
        const url = this.urlInput.value.trim();
        
        if (!this.validateURL(url)) {
            this.showError('Please enter a valid URL (must start with http:// or https://)');
            return;
        }
        
        this.processBtn.disabled = true;
        this.result.classList.remove('show');
        
        // Step 1: Move URL to input belt
        this.urlText.textContent = this.truncateURL(url);
        this.urlPackage.classList.add('moveToMachine');
        
        await this.delay(1500);
        
        // Step 2: Machine processing
        this.machine.classList.add('processing');
        this.machine.querySelector('.status').textContent = 'PROCESSING';
        this.urlPackage.style.display = 'none';
        
        // API call
        try {
            const shortUrl = await this.callAPI(url);
            
            await this.delay(2000);
            
            // Step 3: Output short URL
            this.shortText.textContent = shortUrl;
            this.shortPackage.style.display = 'block';
            this.shortPackage.classList.add('moveFromMachine');
            
            await this.delay(1500);
            
            // Step 4: Show final result
            this.finalUrl.textContent = shortUrl;
            this.result.classList.add('show');
            
        } catch (error) {
            this.showError('Error processing URL. Please try again.');
            console.error(error);
        } finally {
            this.resetFactory();
        }
    }
    
    async callAPI(url) {
        const API_URL = '{{API_GATEWAY_URL}}';
        
        try {
            const response = await fetch(`${API_URL}/create`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ long_url: url })
            });
            
            if (response.ok) {
                const data = await response.json();
                return data.short_url;
            } else {
                const errorData = await response.json();
                throw new Error(errorData.error || 'API request failed');
            }
        } catch (error) {
            console.error('API Error:', error);
            throw error;
        }
    }
    
    resetFactory() {
        setTimeout(() => {
            this.machine.classList.remove('processing');
            this.machine.querySelector('.status').textContent = 'READY';
            this.urlPackage.classList.remove('moveToMachine');
            this.shortPackage.classList.remove('moveFromMachine');
            this.urlPackage.style.display = 'block';
            this.shortPackage.style.display = 'block';
            this.processBtn.disabled = false;
            this.urlText.textContent = 'Enter URL...';
            this.shortText.textContent = 'Short URL';
        }, 1000);
    }
    
    validateURL(url) {
        if (!url) return false;
        
        try {
            const urlObj = new URL(url);
            return urlObj.protocol === 'http:' || urlObj.protocol === 'https:';
        } catch {
            return false;
        }
    }
    
    showError(message) {
        const toast = document.createElement('div');
        toast.className = 'toast-error';
        toast.innerHTML = `
            <i class="fas fa-exclamation-circle"></i>
            <span>${message}</span>
        `;
        
        document.body.appendChild(toast);
        
        setTimeout(() => {
            toast.classList.add('slide-out');
            setTimeout(() => toast.remove(), 300);
        }, 3000);
    }
    
    truncateURL(url) {
        return url.length > 25 ? url.substring(0, 25) + '...' : url;
    }
    
    delay(ms) {
        return new Promise(resolve => setTimeout(resolve, ms));
    }
    
    clearError() {
        // No longer needed for popup errors
    }
    
    copyToClipboard() {
        const urlToCopy = this.finalUrl.textContent.trim();
        if (!urlToCopy) return;
        
        navigator.clipboard.writeText(urlToCopy).then(() => {
            const originalIcon = this.copyBtn.innerHTML;
            this.copyBtn.innerHTML = '<i class="fas fa-check"></i>';
            this.copyBtn.style.background = '#27ae60';
            
            setTimeout(() => {
                this.copyBtn.innerHTML = originalIcon;
                this.copyBtn.style.background = '';
            }, 2000);
        }).catch(err => {
            console.error('Copy failed:', err);
            // Fallback for older browsers
            const textArea = document.createElement('textarea');
            textArea.value = urlToCopy;
            document.body.appendChild(textArea);
            textArea.select();
            document.execCommand('copy');
            document.body.removeChild(textArea);
        });
    }
}

// Initialize the factory when DOM is loaded
document.addEventListener('DOMContentLoaded', () => {
    new URLFactory();
});
