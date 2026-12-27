"
I am macOS: a Unix whose OpenSSL is the one that the virtual machine brings.

	DsSystem current openSSLAdvice
"
Class {
	#name : 'DsMacSystem',
	#superclass : 'DsUnixSystem',
	#category : 'Distributed-System',
	#package : 'Distributed',
	#tag : 'System'
}

{ #category : 'libraries' }
DsMacSystem >> openSSLAdvice [

	^ 'Use a virtual machine that brings its OpenSSL, as those of pharo.org do'
]
