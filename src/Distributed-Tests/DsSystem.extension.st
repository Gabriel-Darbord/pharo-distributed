Extension { #name : 'DsSystem' }

{ #category : '*Distributed-Tests' }
DsSystem >> isPrivate: aFileReference [
	"Whether nobody but the user of this process can read, write or enter the directory."

	^ self subclassResponsibility
]

{ #category : '*Distributed-Tests' }
DsSystem >> suspend: pid [
	"The process goes on to exist and does nothing, as one that hangs."

	self subclassResponsibility
]
