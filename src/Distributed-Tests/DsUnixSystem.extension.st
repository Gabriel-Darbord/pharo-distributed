Extension { #name : 'DsUnixSystem' }

{ #category : '*Distributed-Tests' }
DsUnixSystem >> isPrivate: aFileReference [

	^ (LibC resultOfCommand: 'ls -ld ' , aFileReference fullName) beginsWith: 'drwx------'
]

{ #category : '*Distributed-Tests' }
DsUnixSystem >> stopSignal [

	^ 19
]

{ #category : '*Distributed-Tests' }
DsUnixSystem >> suspend: pid [
	"Stop the process where it is. It keeps its connections and says nothing."

	DsLibC uniqueInstance kill: pid signal: self stopSignal
]
