"
I am macOS: a Unix whose OpenSSL is the one that the virtual machine brings.

	DsSystem current libraryFilesOf: 'libssl' version: '3'
"
Class {
	#name : 'DsMacSystem',
	#superclass : 'DsUnixSystem',
	#category : 'Distributed-System',
	#package : 'Distributed',
	#tag : 'System'
}

{ #category : 'libraries' }
DsMacSystem >> libraryFilesOf: aName version: aString [

	^ { (Smalltalk vm binary parent / 'Plugins' / ('{1}.{2}.dylib' format: {
			    aName.
			    aString })) fullName }
]

{ #category : 'libraries' }
DsMacSystem >> openSSLAdvice [

	^ 'Use a virtual machine that brings its OpenSSL, as those of pharo.org do'
]
